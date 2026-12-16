# Monitoring and diagnosis

The local monitoring stack is managed by Flux with pinned kube-prometheus-stack chart 96.3.0. It includes Prometheus, Grafana, Alertmanager, and kube-state-metrics, plus a blackbox HTTP exporter and Kafka consumer-lag exporter. It has one instance of each service. Prometheus retains six hours of data with a 1 GB retention-size limit on a 2 GiB PVC. Grafana dashboards and datasource configuration are provisioned from Git; its local UI state is ephemeral. Alertmanager state is ephemeral. None of these UIs has a public gateway route.

Node exporter and inaccessible Minikube control-plane targets are disabled. Kubelet/cAdvisor provides pod CPU/memory aggregates in this Minikube runtime; kube-state-metrics supplies workload readiness and restart counts. The dashboard uses the observed pod-cgroup series rather than assuming individual-container CPU labels are available. The exporters do not modify application code or add application instrumentation. Kubernetes API access is required by the operator and collectors; application service accounts remain unchanged. The standard vendor chart includes its own controller RBAC and images; successful application image CI is not a vulnerability assessment of those vendor components.

Grafana loads dashboard and datasource files directly. It needs no Kubernetes watcher sidecars or API permissions. All components have resource requests and limits. A complete-stack measurement was 5.644 GiB of the assessment node's 8 GiB; this is an observation, not a guaranteed maximum.

Grafana subsequently exceeded its initial 256 MiB limit during dashboard use and restarted, interrupting its port-forward. Its memory request is now 128 MiB and limit 512 MiB. If a pod restarts, rerun the access script to restore the forward.

## Access

After the foundation/application deployment:

```bash
bash scripts/bootstrap-monitoring-secrets.sh
bash scripts/access-monitoring.sh
```

Open http://localhost:3000/d/shortener-operations and log in as `admin`. Retrieve its generated password locally:

```bash
kubectl --context=swisscom-assessment -n monitoring get secret monitoring-grafana -o jsonpath='{.data.admin-password}' | base64 --decode
```

Secrets are generated outside Git; rerunning bootstrap preserves them. The public resource name `monitoring-grafana` is a non-credential scanner false positive and is allowed only as that exact captured value in the supplemental configuration-literal detector. Other credential values and standard Gitleaks rules remain active.

For operator diagnosis, use separate localhost-only forwards when needed:

```bash
kubectl --context=swisscom-assessment -n monitoring port-forward svc/monitoring-prometheus 9090:9090 --address=127.0.0.1
kubectl --context=swisscom-assessment -n monitoring port-forward svc/monitoring-alertmanager 9093:9093 --address=127.0.0.1
```

## Dashboard and probes

The single dashboard shows redirect probe success, Deployment availability, gateway request rate, 5xx ratio, p95 latency, pod CPU/memory, statistics-consumer lag, and container restarts. Rate/histogram panels need traffic and a few scrape intervals; lack of observations is not proof of zero latency/errors. The error ratio displays zero when request traffic exists but no 5xx series has been created.

A dedicated demo-account link, `/r/5`, redirects to `https://example.net/monitoring`. Its 30-second probe passes through the real gateway with the application Host header, requires HTTP 303 and the exact Location header, and never follows the external destination. This creates Kafka hit events and increases that link's statistics; counts include synthetic traffic. Do not delete/change this fixture without updating the probe. Java health probes use internal Services with explicit NetworkPolicy access. Their health endpoints are still excluded from public routes.

This link is application data, not a Helm seed. After a fresh database installation, create a link to that URL through the authenticated `/admin` API, then set the returned ID in `platform/monitoring/values.yaml` before reconciling. Do not assume a fresh database assigns ID 5. A missing fixture correctly raises a probe alert.

The Kafka exporter needs broker discovery across namespaces. Kafka now advertises its full service DNS name, rather than a short name resolvable only in the application namespace. No CoreDNS or pod host-alias workaround is used.

## Alerts and response

Rules cover failed probes (1 minute), unavailable Deployments/StatefulSets (2 minutes), repeated restarts (2 minutes), statistics lag above 10 events (2 minutes), gateway 5xx above 5% (2 minutes), and an unreachable monitoring target (1 minute). These are demo thresholds, not established production SLOs. All alerts are owned by the assessment operator.

Alertmanager groups alerts and retains them locally. It has no email, Slack, webhook, or other external notification receiver, so no messages are sent to anyone. Its default chart routes are explicitly replaced with an empty child-route list to avoid references to removed default receivers.

When an alert fires:

1. Check the alert labels and affected target, then current rollout/Helm status.
2. Inspect pod readiness, events, restarts, CPU/memory, and container logs.
3. Follow dependencies: gateway → shortener/redirect → PostgreSQL/Redis/Kafka; statistics lag → consumer and broker.
4. Check the latest Git release and deployment evidence. Revert the release through Git when appropriate; preserve database volumes and take a backup before destructive recovery.
5. Record cause, impact, corrective action, and a follow-up check. Do not silence a failing check to make the dashboard green.

Useful commands:

```bash
kubectl --context=swisscom-assessment -n robb-quokka-prod get pods,events,helmrelease
kubectl --context=swisscom-assessment -n robb-quokka-prod logs deploy/statistics --tail=100
kubectl --context=swisscom-assessment -n monitoring get pods,helmrelease
```

## Verified checkpoint

[Recorded live checks](evidence/monitoring.json) show seven Ready monitoring pods, all 15 scrape targets healthy, all nine dashboard panels returning data, Kafka lag at zero, and seven healthy alert rules. A temporary Probe checked an intentionally missing gateway path. The existing failure rule became firing and reached Alertmanager's local receiver. Removing that Probe allowed the alert to resolve; no test Probe or active alert remains. Application workloads were not deliberately stopped for this test.

[CI passed](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49772708755), including all three service builds, tests, native security gates, and image publication. Repeated Maven wrapper downloads had hit HTTP 429; Java verification now uses a digest-pinned Maven 3.9.9/JDK 17 container running as the caller, with a writable per-service cache. Application logic, tests, and wrapper files were preserved. A separate local non-root Maven run also passed all nine shortener tests.

During installation, Grafana watcher sidecars exceeded the initial memory budget; replacing them with direct file provisioning removed that overhead. Kafka's advertised service name was made fully qualified for exporter discovery across namespaces. Alertmanager's inherited child routes were explicitly cleared. These corrections are committed to the deployment configuration.

The setup does not add tracing, a log-storage cluster, application Prometheus endpoints, production notification escalation, or monitoring high availability. Use container logs, external behavior, gateway metrics, resource metrics, and lag together; no single probe proves the complete system is healthy. Native Java/Go reliability and sensitive-logging findings remain open.
