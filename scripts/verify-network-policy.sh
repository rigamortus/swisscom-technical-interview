#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/platform/versions.env"
[[ "$ASSESSMENT_PROFILE" == swisscom-assessment ]] || exit 1
k() { kubectl --context="$ASSESSMENT_PROFILE" --request-timeout=30s "$@"; }
ns="assessment-netpol-check-$(date +%s)-$$"
k create namespace "$ns"
trap 'k delete namespace "$ns" --wait=false >/dev/null' EXIT
k label namespace "$ns" pod-security.kubernetes.io/enforce=restricted pod-security.kubernetes.io/enforce-version=v1.35
python3 - "$NETWORK_TEST_IMAGE" <<'PY' | k -n "$ns" apply -f -
import json, sys
pods=[]
for name, label in [('server',{'role':'server'}),('allowed',{'access':'allowed'}),('denied',{'access':'denied'})]:
    container={'name':name,'image':sys.argv[1],'imagePullPolicy':'IfNotPresent',
        'command':['sh','-c','mkdir -p /tmp/www; printf policy-test-ok > /tmp/www/index.html; exec httpd -f -p 8080 -h /tmp/www'] if name=='server' else ['sleep','3600'],
        'resources':{'requests':{'cpu':'10m','memory':'16Mi'},'limits':{'cpu':'100m','memory':'64Mi'}},
        'securityContext':{'allowPrivilegeEscalation':False,'readOnlyRootFilesystem':True,'capabilities':{'drop':['ALL']}}}
    spec={'automountServiceAccountToken':False,'securityContext':{'runAsNonRoot':True,'runAsUser':10000,'runAsGroup':10000,'fsGroup':10000,'seccompProfile':{'type':'RuntimeDefault'}},'containers':[container]}
    if name=='server':
        container['volumeMounts']=[{'name':'tmp','mountPath':'/tmp'}]
        container['readinessProbe']={'tcpSocket':{'port':8080},'initialDelaySeconds':1,'periodSeconds':2}
        spec['volumes']=[{'name':'tmp','emptyDir':{}}]
    pods.append({'apiVersion':'v1','kind':'Pod','metadata':{'name':name,'labels':label},'spec':spec})
print(json.dumps({'apiVersion':'v1','kind':'List','items':pods}))
PY
k -n "$ns" wait --for=condition=Ready pods --all --timeout=300s
ip=$(k -n "$ns" get pod server -o jsonpath='{.status.podIP}')
# A denied probe still requires a successful API exec; API errors cannot count as policy denial.
probe() { k -n "$ns" exec "$1" -- sh -c 'if result=$(wget -q -T 3 -O - "$1"); then printf "%s" "$result"; else printf BLOCKED; fi' sh "http://$ip:8080"; }
expect() {
  local client=$1 expected=$2 result attempt
  for attempt in {1..15}; do
    result=$(probe "$client") || return 1
    if [[ "$result" == "$expected" ]]; then printf 'PASS %s: %s\n' "$3" "$result"; return 0; fi
    sleep 1
  done
  printf 'FAIL %s: got %s, expected %s\n' "$3" "$result" "$expected" >&2; return 1
}
expect allowed policy-test-ok 'unrestricted allowed client reaches server'
expect denied policy-test-ok 'unrestricted denied client reaches server'
cat <<'YAML' | k -n "$ns" apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-server-ingress
spec:
  podSelector:
    matchLabels: {role: server}
  policyTypes: [Ingress]
  ingress: []
YAML
expect allowed BLOCKED 'default-deny blocks previously working client'
cat <<'YAML' | k -n "$ns" apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-selected-client
spec:
  podSelector:
    matchLabels: {role: server}
  policyTypes: [Ingress]
  ingress:
    - from:
        - podSelector:
            matchLabels: {access: allowed}
      ports: [{protocol: TCP, port: 8080}]
YAML
expect allowed policy-test-ok 'selected ingress client reaches server'
expect denied BLOCKED 'unselected ingress client stays blocked'
cat <<'YAML' | k -n "$ns" apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-client-egress
spec:
  podSelector:
    matchLabels: {access: allowed}
  policyTypes: [Egress]
  egress: []
YAML
expect allowed BLOCKED 'default-deny egress blocks otherwise permitted traffic'
cat <<'YAML' | k -n "$ns" apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-client-to-server
spec:
  podSelector:
    matchLabels: {access: allowed}
  policyTypes: [Egress]
  egress:
    - to:
        - podSelector:
            matchLabels: {role: server}
      ports: [{protocol: TCP, port: 8080}]
YAML
expect allowed policy-test-ok 'selected egress restores permitted traffic'
expect denied BLOCKED 'unselected ingress remains blocked after egress change'
printf 'NetworkPolicy verification passed: 8 assertions (ingress and egress).\n'
