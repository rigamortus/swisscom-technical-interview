# Baseline results

Recorded 15 December 2026, before remediation. These results describe the supplied system; see [security fixes](security-fixes.md) for changes and the [main README](../README.md) for current status.

## Environment

WSL2, Linux amd64, approximately 15 GiB RAM and 14 logical CPUs. Docker 29.4.3 and Minikube 1.38.1 were available. The original Kubernetes 1.35.1 profile had system pods only, hostpath storage and no identified NetworkPolicy controller. Helm, Flux, Java, Maven and Go were absent from PATH.

## Results

| Check | Result |
|---|---|
| Compose parsing | Passed |
| Shortener Maven verification | Nine tests passed; JAR packaged |
| Statistics Maven verification | JAR packaged; no supplied tests |
| Redirect builder | Passed with Go 1.17.13 despite `go.mod` declaring 1.23 |
| Runtime smoke test | 18 assertions passed: OIDC, ownership, CRUD, redirect and Kafka/statistics |

Java verification used Maven 3.9.9/JDK 17 containers and temporary source copies. It did not exercise the bundled wrapper. The Go mismatch was a maintenance issue, not a reproduced build failure.

Statistics packaged Commons Text 1.9 and Log4j API/SLF4J bridge 2.20.0; no Log4j 1.2.17 JAR was found. Library presence alone does not demonstrate exploitability.

## Runtime findings

- Both Java `/actuator/env` endpoints and Go `/debug/pprof/` returned 200 without authentication.
- Redirects retained the cached destination after link update and deletion; internal lookup correctly returned 404 after deletion.

The diagnostic Compose project used localhost bindings, generated credentials, no debugger/socket privileges and bounded resources. These deployment overrides were needed to test safely; application files were unchanged.

Temporary containers, network, volume and credentials were removed. All 49 supplied application/build/configuration files matched their original hashes. The original Minikube profile was unchanged during this check.

Evidence: [builds/libraries](evidence/baseline-builds.json), [runtime](evidence/baseline-runtime.json), [images](evidence/baseline-images.txt). These baseline results do not prove later Kubernetes, security-gate or recovery behavior.
