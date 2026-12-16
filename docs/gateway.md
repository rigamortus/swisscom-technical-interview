# Local gateway access

Traefik OSS 3.8.2 (Helm chart 43.3.0) implements Gateway API 1.7.0. Flux installs standard Gateway API CRDs from pinned upstream commit `e26d183dbbc1bb782b78addbd26faba03955c152`, then the controller, then routes. CRDs are not pruned: deleting them would delete API resources. Traefik-specific CRDs and Ingress providers are disabled.

The controller uses the upstream chart's read-only discovery permissions, including Secret reads, plus Gateway status updates. It is not cluster-admin. Provider watches are limited to `traefik` and `robb-quokka-prod`; these watch filters do not narrow the upstream ClusterRole itself. Application service accounts still have no API tokens. Traefik runs non-root with a read-only root filesystem and bounded resources. Its dashboard is disabled; metrics have no public route.

## Browser access

Add this line to the Windows hosts file using an administrator editor:

```text
127.0.0.1 shortener.test auth.shortener.test
```

Then keep this command running from WSL:

```bash
bash scripts/access-gateway.sh
```

Open **http://shortener.test:8080/admin**. This redirects to Keycloak at `http://auth.shortener.test:8080/auth`, then back to the exact application callback. After login, `/admin` returns JSON; no separate frontend is supplied. The single localhost-only forward sends both hostnames through the real gateway. Port 8080 avoids elevated binding permissions. Gateway listener 8000 maps through Service port 80 to the local forward; no paid load balancer or Minikube tunnel is required.

Use the generated `demo` or `demo2` password from the assessment Secret. An authorized operator can retrieve just the chosen password locally:

```bash
kubectl --context=swisscom-assessment -n robb-quokka-prod get secret assessment-credentials -o jsonpath='{.data.demo-password}' | base64 --decode
```

Do not commit passwords or include them in screenshots. HTTP is accepted only for this trusted local demo; production needs TLS.

## Route boundaries

Only `/admin`, `/oauth2`, `/login`, and `/r` are routed on `shortener.test`. Only `/auth/realms/shortener` and `/auth/resources` are routed on `auth.shortener.test`. Matches use path segments, not arbitrary string prefixes. Everything else returns 404, including lookup, Actuator, statistics, profiling, dashboard, Keycloak admin, and the master realm. No deny middleware or placeholder backend is used.

Only application-namespace HTTPRoutes may attach to the Gateway. Backends stay in the same namespace as their routes; no cross-namespace backend grants are needed. NetworkPolicy allows Traefik pods in the controller namespace to reach only the three required backend ports. Existing application default-deny policies remain active. The controller namespace retains normal Kubernetes API connectivity; it is not claimed to have default-deny egress.

No application Java/Go changes, pod DNS overrides, or host aliases are involved. Public URL settings are deployment values. Application authentication, disabled CSRF, cache behavior, and other source findings remain unchanged.


## Verified checkpoint

All six Flux Kustomizations are Ready, the Traefik HelmRelease is Ready, and the Gateway is Programmed. All three HTTPRoutes are Accepted with resolved backend references. The 21 gateway assertions passed, covering both real OIDC logins, create/delete, ownership rejection, public redirects, public realm discovery, and 12 excluded paths returning 404. Spring Security adds a normal saved-request query parameter after login; the checks validate the destination path and successful authenticated API operations.

Windows requests, without hostname overrides, returned 302 for the admin path and 200 for realm discovery. The hosts entry was added by the owner; the session did not have administrator access to edit it. No Windows DNS cache flush was performed because that command required elevation. Linux functional tests used client-only hostname resolution to the same gateway port; no application or pod DNS workaround was introduced.

[Evidence](evidence/gateway.json) records accepted routes and checks. [CI run 49756624275](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49756624275) passed all eight jobs. The Traefik image scan had zero HIGH/CRITICAL entries and two UNKNOWN entries. The original Minikube profile stayed stopped; only the existing assessment profile was resumed.

If the laptop or cluster restarts, resume the existing profile with `bash scripts/start-assessment-cluster.sh`, wait for the workloads, then run `bash scripts/access-gateway.sh` again. The local forward must stay running while using the browser. Closing it does not stop or delete the workloads.
