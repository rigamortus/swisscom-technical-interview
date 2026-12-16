# Local platform

The `swisscom-assessment` Minikube profile uses Docker, Calico, four CPUs and 8 GiB RAM. The original `minikube` profile is preserved separately.

## Setup

Requires Linux amd64, Docker, Minikube, kubectl, Python 3, Git and outbound HTTPS. Run from the repository root:

```bash
bash scripts/install-platform-tools.sh
bash scripts/start-assessment-cluster.sh
bash scripts/verify-network-policy.sh
bash scripts/bootstrap-flux.sh
bash scripts/verify-gitops.sh
```

Tools go into ignored `.tools/bin`. [versions.env](../platform/versions.env) pins Minikube 1.38.1, Kubernetes 1.35.1, Helm 4.3.3 and Flux 2.10.2. Downloads are checksum-verified. Calico is installed through Minikube; observed version: 3.31.3.

Flux starts reconciling all checked-in components. Create the [application](application.md) and [Grafana](monitoring.md) Secrets next; their releases need those credentials before becoming Ready.

## GitOps and access

Flux reads public repository `rigamortus/swisscom-technical-interview`, branch `main`, path `clusters/assessment`. Only source, Kustomize and Helm controllers are installed. GitHub credentials and CI kubeconfigs are not required.

Flux has cluster administration permissions in this single-operator demo. Review repository changes carefully; shared production use needs narrower permissions.

The application namespace enforces baseline Pod Security and warns/audits against restricted rules. Default-deny ingress/egress is supplemented by DNS and specific application, gateway and monitoring flows.

## Host-specific fixes

- Minikube did not enforce the requested CPU quota on this host. The start script also sets the Docker node's limit to four CPUs; memory is limited to 8 GiB.
- The node's original upstream DNS resolver timed out. The start script backs it up and configures reachable resolvers inside the assessment node only. It restarts CoreDNS if needed; it does not edit the host resolver or CoreDNS Corefile. Corporate/VPN networks may need different upstreams in `versions.env`.

## Use

```bash
kubectl --context=swisscom-assessment get pods -A
.tools/bin/flux --context=swisscom-assessment get all -A
minikube stop -p swisscom-assessment
bash scripts/start-assessment-cluster.sh
```

Stopping retains data. Deleting the profile, namespace or PVCs can destroy it. Restart local port-forwards after a cluster or pod restart.

## Evidence

Eight ingress/egress assertions passed, including working connection controls and selective allows. Flux restored a manually changed proof ConfigMap from Git. These checks establish policy enforcement and reconciliation; release rollback is a separate exercise.

Evidence: [network policies](evidence/platform-network-policy.txt), [GitOps](evidence/platform-gitops.txt), [foundation](evidence/platform-foundation.json).
