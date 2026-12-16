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

The live allocation check found that Minikube recorded the four-CPU request but did not set a Docker CPU quota or cpuset on this host. The start script therefore also applies `docker update --cpus=4` to the assessment node container. Memory was already limited to 8 GiB. Verify the actual Docker cgroup limits rather than treating requested profile settings or Kubernetes-reported host capacity as proof of enforcement.

## Assessment-node DNS

Initial diagnosis found that Kubernetes service names resolved, but CoreDNS upstream queries to the node's Docker bridge resolver timed out. Direct pod queries to `1.1.1.1` and `8.8.8.8` succeeded. The bootstrap now runs [configure-assessment-dns.sh](../scripts/configure-assessment-dns.sh): it backs up the assessment node's original resolver file once, writes explicit upstreams from `versions.env`, and restarts that cluster's CoreDNS pods only when configuration changes.

This changes `/etc/resolv.conf` inside the `swisscom-assessment` node container, not the laptop/WSL resolver or original profile. It does not alter the CoreDNS Corefile, introduce OIDC host aliases, or route internal service discovery to public DNS; Kubernetes internal names still resolve through the normal CoreDNS Kubernetes plugin. The chosen public upstreams suit this internet-connected demonstration. Corporate/VPN environments may require reachable approved resolvers instead; update and test those deliberately rather than editing host DNS.

Rerun the start script when recreating or reconfiguring the profile; it includes this idempotent resolver setup. A manual `minikube start` alone does not guarantee restoration of bootstrap DNS settings after a reset.

## GitOps boundaries

- Git URL: `https://github.com/rigamortus/swisscom-technical-interview`, branch `main`.
- Root reconciliation path: [clusters/assessment](../clusters/assessment/kustomization.yaml).
- Controller installation: generated [gotk-components.yaml](../clusters/assessment/flux-system/gotk-components.yaml), pinned to Flux 2.10.2. Only source, Kustomize, and Helm controllers are installed; no notification or image-automation controllers.
- Synchronization: [gotk-sync.yaml](../clusters/assessment/flux-system/gotk-sync.yaml) reads the public repository over HTTPS, without GitHub credentials or a write-capable deploy key in the cluster.
- Foundation reconciliation: [platform-core.yaml](../clusters/assessment/platform-core.yaml) applies [platform/core](../platform/core/kustomization.yaml) and waits for readiness.
- Flux has cluster administration capability to reconcile its own components and the foundation. This is a trusted single-operator demo, not a hardened multi-tenant control plane. Restrict its repository changes and bootstrap access; production needs a deliberate RBAC/ownership model.

The initial GitOps upload contains platform scripts/manifests and assessment documentation only. The subsequent CI intake adds the unchanged supplied application files under the documented security-gate policy; see [CI controls](ci.md). No `.env` files, tool binaries, Maven caches, deployment credentials, or raw build logs belong in Git. The initial platform-only commit did not include application paths; the CI intake makes those documentation references available remotely.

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
bash scripts/start-assessment-cluster.sh
```

Stopping saves local resources; Flux catches up when the profile starts again. Stopping is different from deleting. Do not delete the profile to stop it; hostpath data will need a separate backup/recovery procedure once stateful applications are deployed. GitOps pruning/deletion of a namespace is also potentially destructive after workloads and PVCs exist; review those changes as releases.

The first live policy test passed all eight ingress/egress assertions; see [policy evidence](evidence/platform-network-policy.txt). The disposable test namespace was removed. Flux Git synchronization and both Kustomizations subsequently became Ready, and the ConfigMap drift test passed. See [GitOps verification](evidence/platform-gitops.txt) and [foundation evidence](evidence/platform-foundation.json). Helm chart releases, Traefik routing, application deployments, CI/CD gates, monitoring, and recovery demonstrations are outside this foundation checkpoint.

## Verified checkpoint

- The assessment node is Ready with Calico v3.31.3, independently from the existing profile.
- Helm 4.3.3 and Flux CLI 2.10.2 are installed locally; release archive checksums passed.
- Eight ingress/egress policy assertions passed, including working connection controls and restoration after selective allows.
- The public Git source, root `flux-system` Kustomization, and `platform-core` Kustomization reconciled successfully.
- A manual change to the proof ConfigMap was observed, then restored from Git by reconciliation.
- `flux check` passed for all three installed controllers and their CRDs.
- The current kubectl context is still `minikube`; the original cluster retains only its system workloads. Application files remain unchanged.

This completes the foundation checkpoint, not the full deployment. No Helm chart releases or application workloads have been installed. CI gates and first image publication have since passed; see [CI verification](ci.md#first-verified-publication). The [application Helm deployment](application.md) has also been verified. [Gateway routing](gateway.md) and [monitoring](monitoring.md) are now verified. Release/rollback and backup/recovery exercises remain pending.
