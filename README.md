# URL Shortener — DevOps assessment

A Java/Go URL shortener running locally on Minikube. Helm and Flux manage deployment; GitHub Actions builds, scans and publishes images. Traefik handles routing, and Prometheus/Grafana provide monitoring.

This is an interview demo with single-instance services and no paid infrastructure. Application logic and supplied tests are unchanged.

## Access

For an existing installation, start the cluster:

```bash
bash scripts/start-assessment-cluster.sh
```

Run each forward in a separate terminal and leave it open:

```bash
bash scripts/access-gateway.sh
bash scripts/access-monitoring.sh
```

- **Application:** http://shortener.test:8080/admin — [hosts setup and login](docs/gateway.md). Returns JSON; no separate frontend.
- **Grafana:** http://localhost:3000/d/shortener-operations — [credentials](docs/monitoring.md#access).

For a fresh installation, follow [platform setup](docs/platform.md), then [application deployment](docs/application.md).

## Status and documentation

Deployment, CI, login/routing, monitoring and rollback are verified. Load and backup/restore demonstrations remain pending.

- [Design and operating plan](docs/design.md)
- [Step-by-step walkthrough](docs/walkthrough.md)
- [CI pipeline](docs/ci.md)
- [Release and rollback](docs/releases.md)
- [Security fixes](docs/security-fixes.md), [open findings](docs/findings.md) and [exceptions](docs/security-exceptions.md)
- [Assignment](assignment.md) and [original README](docs/original-readme.md)

Trusted local HTTP only. This setup is not production-ready or highly available.
