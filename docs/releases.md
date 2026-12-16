# Release and rollback

Promote a scanned image by changing its digest in `charts/shortener/values.yaml`. Push the change, let Flux apply it, then check Helm, workloads and application behavior. Deployments use `maxUnavailable: 0` and `maxSurge: 1`.

To roll back, revert the release commit in Git and push. Avoid `kubectl rollout undo`: Flux would restore the Git version.

```bash
git revert <release-commit>
git push origin main
.tools/bin/flux --context=swisscom-assessment reconcile source git flux-system
.tools/bin/flux --context=swisscom-assessment reconcile kustomization application --timeout=10m
bash scripts/verify-application.sh
```

Then verify login, ownership, redirects and statistics. Image rollback does not undo database changes.

## Demonstration: 16 December 2026

1. Promoted the statistics digest from passed CI run `49775001035`. Helm became Ready.
2. Set its readiness probe to closed port 1, with a two-minute Helm timeout. The candidate stayed unready; Helm reported `UpgradeFailed`. The previous replica remained Ready.
3. Reverted both changes through Git, restoring the original image and probe. No manual deployment rollback or data deletion was used.

| Check | Result |
|---|---|
| Original statistics image restored and Ready | 4 min 13 sec after starting recovery |
| Full Helm reconciliation | 6 min 15 sec; five-minute target missed |
| Redirect samples during failure and part of recovery | 199/199 correct; not a continuous availability guarantee |
| Functional checks | Login, ownership, CRUD and redirects passed before/after |
| Data | Same two PVCs; existing counter rows retained; new hits consumed |
| Final state | Seven healthy workloads; original configuration restored; CI passed |

Git-to-chart reconciliation and initialization hooks add recovery time. Improve that path and repeat the timing exercise before claiming a five-minute recovery objective.

[Evidence](evidence/release-rollback.json) · [Final CI](https://github.com/rigamortus/swisscom-technical-interview/actions/runs/49847333663)
