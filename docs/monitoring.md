# Monitoring

Flux manages kube-prometheus-stack 96.3.0: Prometheus, Grafana, Alertmanager and kube-state-metrics. Blackbox and Kafka exporters check HTTP behavior and consumer lag. No application instrumentation was added.

Prometheus keeps six hours of data, capped at 1 GB, on a 2 GiB PVC. Grafana configuration comes from Git; UI changes and Alertmanager state are ephemeral. All components have resource limits. Grafana uses a 128 MiB memory request and 512 MiB limit after its initial 256 MiB limit caused an OOM restart.

## Access

```bash
bash scripts/bootstrap-monitoring-secrets.sh
bash scripts/access-monitoring.sh
```

Open http://localhost:3000/d/shortener-operations as `admin`. Retrieve the generated password:

```bash
kubectl --context=swisscom-assessment -n monitoring get secret monitoring-grafana -o jsonpath='{.data.admin-password}' | base64 --decode
```

Bootstrap preserves existing credentials. Keep the forward open; rerun it after a pod or cluster restart. No monitoring UI has a public gateway route.

## Dashboard

| Panel | Purpose |
|---|---|
| Redirect probe | Expected redirect through the gateway |
| Application availability | Ready Deployment replicas |
| Gateway requests/second | Traffic rate |
| Gateway 5xx ratio | Server-error proportion |
| Gateway p95 latency | Response-time indicator |
| Pod CPU | CPU use per application/backing-service pod |
| Pod memory | Working memory per pod |
| Statistics consumer lag | Unprocessed Kafka events |
| Container restarts | Restart counts |

Java health endpoints are also probed internally. CPU/memory use the pod-cgroup series exposed by this runtime. Rate panels need traffic and several scrapes. Node exporter and unavailable control-plane targets are disabled.

The 30-second redirect probe checks `/r/5`, requires HTTP 303 with Location `https://example.net/monitoring`, and does not follow it. **These probes increase that link's hit count.** The fixture is application data: after a fresh database install, create it through the authenticated `/admin` API and update its returned ID in `platform/monitoring/values.yaml`.

## Alerts and diagnosis

Seven rules cover failed probes, unavailable Deployments/StatefulSets, repeated restarts, consumer lag above 10, gateway 5xx above 5%, and unreachable scrape targets. Thresholds last one or two minutes. Alertmanager retains alerts locally; no external notification receiver is configured.

1. Check the alert's target and recent release.
2. Inspect readiness, events, restarts and logs.
3. Follow dependencies: gateway → application → database/cache/broker; lag → statistics consumer and Kafka.
4. Correct the cause or revert the release through Git, then repeat the check.

```bash
kubectl --context=swisscom-assessment -n monitoring get pods,helmrelease
kubectl --context=swisscom-assessment -n robb-quokka-prod logs deploy/statistics --tail=100
kubectl --context=swisscom-assessment -n monitoring port-forward svc/monitoring-prometheus 9090:9090 --address=127.0.0.1
kubectl --context=swisscom-assessment -n monitoring port-forward svc/monitoring-alertmanager 9093:9093 --address=127.0.0.1
```

Run each forward separately. Prometheus: http://localhost:9090; Alertmanager: http://localhost:9093.

## Evidence and limits

[Live checks](evidence/monitoring.json) recorded seven Ready pods, 15 healthy scrape targets, nine populated panels, zero consumer lag and seven healthy alert rules. A temporary Probe against a missing gateway path fired the existing alert, reached Alertmanager, then resolved after removal. No application outage was introduced.

Grafana uses file provisioning without watcher sidecars or API permissions. Collectors/operator require Kubernetes API access. Complete-stack memory was measured at 5.644 GiB of 8 GiB before the Grafana limit increase; this is a snapshot.

There is no tracing, log-storage cluster, application Prometheus instrumentation, external escalation or monitoring HA. Application CI does not assess all monitoring vendor images. Use metrics alongside logs and functional checks.
