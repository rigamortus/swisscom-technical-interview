# Local platform foundation

This step creates an isolated Minikube cluster and a real GitOps control loop. It does not modify or deploy the supplied applications. The original `minikube` profile and current kubectl context remain in place; every deployment command explicitly selects `swisscom-assessment`.

## Reproduction

Prerequisites: Linux amd64, Docker access, Minikube v1.38.1, kubectl, Python 3, Git, and outbound HTTPS. Cluster commands need permission to access Docker and the local Kubernetes API.

```bash
bash scripts/install-platform-tools.sh
bash scripts/start-assessment-cluster.sh
bash scripts/verify-network-policy.sh
bash scripts/bootstrap-flux.sh
bash scripts/verify-gitops.sh
```

Run from the repository root. The Flux bootstrap expects the checked-in cluster/platform manifests to be available on the public repository's `main` branch. Tool binaries live in ignored `.tools/bin`; scripts do not install globally or edit shell startup files. To use the CLIs directly in a terminal:

```bash
export PATH="$PWD/.tools/bin:$PATH"
flux --context=swisscom-assessment get all -A
helm --kube-context=swisscom-assessment list -A
kubectl --context=swisscom-assessment get pods -A
```

[versions.env](../platform/versions.env) pins Helm 4.3.3, Flux 2.10.2, Minikube 1.38.1, Kubernetes 1.35.1, and the 4-CPU/8192-MiB assessment profile. The tool installer verifies SHA-256 checksums published with the pinned official releases; it does not claim independent signature verification. Kubernetes 1.35.1 matches the existing locally available demonstration version, not a claim of the latest security patch. Before production use, select supported patched versions and retest compatibility.

The CNI is installed using Minikube's `--cni=calico` integration, not maintained separately by Flux. Record its actual image versions in verification evidence when the cluster is ready. This keeps first bootstrap reproducible at the Minikube version level while leaving CNI patching coupled to Minikube; independently pinned CNI lifecycle management is a future improvement.

## GitOps boundaries

- Git URL: `https://github.com/rigamortus/swisscom-technical-interview`, branch `main`.
- Root reconciliation path: [clusters/assessment](../clusters/assessment/kustomization.yaml).
- Controller installation: generated [gotk-components.yaml](../clusters/assessment/flux-system/gotk-components.yaml), pinned to Flux 2.10.2. Only source, Kustomize, and Helm controllers are installed; no notification or image-automation controllers.
- Synchronization: [gotk-sync.yaml](../clusters/assessment/flux-system/gotk-sync.yaml) reads the public repository over HTTPS, without GitHub credentials or a write-capable deploy key in the cluster.
- Foundation reconciliation: [platform-core.yaml](../clusters/assessment/platform-core.yaml) applies [platform/core](../platform/core/kustomization.yaml) and waits for readiness.
- Flux has cluster administration capability to reconcile its own components and the foundation. This is a trusted single-operator demo, not a hardened multi-tenant control plane. Restrict its repository changes and bootstrap access; production needs a deliberate RBAC/ownership model.

The initial GitOps upload contains platform scripts/manifests and assessment documentation only. Supplied application files remain local until the artifact-intake/security-gate work defines their publication and scanning treatment. No `.env` files, tool binaries, Maven caches, deployment credentials, or raw build logs belong in Git. Documentation source references resolve in the working directory; corresponding application paths will appear in the remote repository only after that intake step.

## Foundation controls

The application namespace is `robb-quokka-prod`. Its Pod Security Admission level enforces **baseline**, with **restricted** warnings and audit at Kubernetes v1.35. This prevents baseline violations such as privileged containers and hostPath mounts; it does not enforce non-root execution or every restricted-level control. Apply stronger container settings as compatibility is verified against the unchanged images. Do not describe restricted-level warnings as enforcement.

The namespace starts with default-deny ingress and egress, plus a specific DNS egress rule for CoreDNS in `kube-system`. No application-to-application or browser ingress flow is allowed yet; those rules must accompany the later deployment. Flux's own namespace uses its generated controller policies; it is not subject to the application namespace's deny policy.

The independent policy test uses a unique disposable namespace with restricted Pod Security Admission, non-root pods, no service-account tokens, and direct pod-IP HTTP probes. It checks:

1. Both clients connect before restrictions, establishing a working server/network control.
2. Default-deny ingress blocks a previously working connection.
3. A label-specific ingress allow restores the selected client, while the other stays blocked.
4. Default-deny egress blocks otherwise permitted traffic.
5. A specific egress allow restores only the permitted path; the denied ingress client stays blocked.

A successful API exec is required even for a denied probe, so loss of API access cannot pass as policy enforcement. The test namespace is deleted on exit. This demonstrates ingress/egress enforcement, not an exhaustive audit of every future application network path.

The `reconciliation-proof` ConfigMap is deliberately harmless. A manual change to its `managed-by` value followed by reconciliation must restore `Flux`, proving that deployed state comes from Git. It is not application release rollback or Helm drift detection.

## Operating the profile

```bash
minikube stop -p swisscom-assessment
minikube start -p swisscom-assessment --keep-context
```

Stopping saves local resources; Flux catches up when the profile starts again. Stopping is different from deleting. Do not delete the profile to stop it; hostpath data will need a separate backup/recovery procedure once stateful applications are deployed. GitOps pruning/deletion of a namespace is also potentially destructive after workloads and PVCs exist; review those changes as releases.

The first live policy test passed all eight ingress/egress assertions; see [policy evidence](evidence/platform-network-policy.txt). The disposable test namespace was removed. Flux controller reconciliation and drift correction are the remaining checks for this checkpoint. Helm chart releases, Traefik routing, application deployments, CI/CD gates, monitoring, and recovery demonstrations are outside this foundation checkpoint.
