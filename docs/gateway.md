# Browser access and routing

Traefik OSS 3.8.2, chart 43.3.0, implements Gateway API 1.7.0. Flux installs pinned CRDs, then the controller, then routes. CRDs are not pruned because deleting them also deletes their resources.

## Open the app

Add to `C:\Windows\System32\drivers\etc\hosts` using an administrator editor:

```text
127.0.0.1 shortener.test auth.shortener.test
```

Keep this running in WSL:

```bash
bash scripts/access-gateway.sh
```

Open http://shortener.test:8080/admin and log in as `demo`. It returns JSON; there is no separate frontend. Retrieve the generated password locally:

```bash
kubectl --context=swisscom-assessment -n robb-quokka-prod get secret assessment-credentials -o jsonpath='{.data.demo-password}' | base64 --decode
```

The localhost forward handles both hostnames. No tunnel or paid load balancer is needed. Rerun it after a pod or cluster restart. HTTP is for this trusted local demo only.

## Routes

| Host | Allowed path prefixes |
|---|---|
| `shortener.test` | `/admin`, `/oauth2`, `/login`, `/r` |
| `auth.shortener.test` | `/auth/realms/shortener`, `/auth/resources` |

Matching uses path segments. Unmatched paths return 404, including `/retrieve`, Actuator, statistics, profiling, dashboards, Keycloak admin and the master realm. Only application-namespace routes can attach to the Gateway. NetworkPolicy allows Traefik to reach the required backends.

Keycloak has a fixed browser URL and internal backchannel access. No pod DNS overrides or host aliases are used.

## Permissions and evidence

Traefik runs non-root with a read-only filesystem and resource limits. Its upstream ClusterRole permits discovery, including Secret reads, and Gateway status updates. Namespace watch filters do not narrow that ClusterRole. The dashboard is disabled; metrics have no public route.

Twenty-one checks passed: two OIDC logins, create/delete, ownership rejection, redirects, realm discovery and 12 excluded paths. Windows browser-path checks also passed. The intake image scan recorded zero HIGH/CRITICAL and two UNKNOWN findings.

[Gateway evidence](evidence/gateway.json). Application CSRF and other [open findings](findings.md) remain unchanged.
