# Postmortem 1: the automatic rollback worked, and the app stayed broken

**What:** a deliberately bad release, 11 December 2026. **Impact:** every save failed for 13 minutes. Reads never failed.

## The release
It was wrong in two ways at once ([drills/bad-release](../../drills/bad-release)):
1. Its migration renamed the column `completed` to `is_done`, which the running version still used.
2. It listened on port 5999 instead of 5003, so it could never pass a health check.

I expected ECS to catch the second problem and put everything back. It did catch it. It did not put everything back.

## Timeline (IST)
| Time | What happened |
|---|---|
| 18:38:12 | Deploy starts. A script sends steady traffic the whole time. |
| **18:38:42** | **Migration runs. Every save starts returning 500**, before any new container exists. |
| 18:39:12 | ECS starts new containers. The load balancer calls them unhealthy. |
| 18:43:23 | Fourth failed container. The circuit breaker trips. |
| 18:43:43 | Rollback done. The old version is live, all health checks are green, the deploy script exits with an error. **Saves still fail.** |
| 18:47:36 | I try the obvious fix: redeploy the last good version. |
| 18:50:06 | It refuses: `The migration directory is corrupt, the following files are missing` |
| **18:51:46** | Migration undone, using the *bad* image. **Saves work again.** |
| 18:53:28 | Good version redeployed and verified. |

![ECS console: rolled back because the circuit breaker threshold was exceeded](../proof/screenshots/ecs-circuit-breaker-rollback.png)

**It's repeatable.** I rebuilt everything on 15 December and shipped the same release again, and it failed the same way: the breaker tripped after 3 failed containers, the good version was refused with the same error, and saves were down for 10 minutes (1,178 of 2,146 failed) against 0 of 4,293 reads. I knew the fix this time, so it was shorter. The screenshots here are from that run.

## What I didn't expect
**1. The rollback covers code, not the database.** I knew this in theory ([ADR 0004](../decisions/0004-deploys-rolling-expand-contract.md)). What I hadn't thought through is that the outage starts when the *migration* runs, not when the new containers do, so the circuit breaker can't prevent it however fast it is.

**2. You can't ship a fix.** The database's migration history lists the bad migration. The good image doesn't contain that file, so Knex refuses to run at all, and every deploy starts with a migration. The only image that can undo it is the broken one. That became [scripts/undo-migration.sh](../../scripts/undo-migration.sh).

**3. Everything looked healthy.** `/api/health` and `/api/ready` returned 200, and 4,300 of 4,300 reads succeeded. Worse, the list was silently *wrong*: with `completed` missing from the response, finished tasks showed up as unfinished. Only the 5xx alarm noticed.

**What users saw:**
![App showing "Failed to update task"](../proof/screenshots/app-broken-after-rollback.png)

**What noticed:**
![CloudWatch 5xx alarm firing](../proof/screenshots/cloudwatch-alarm-firing.png)

**4. Only half the app rolled back.** Each ECS service rolls back on its own. The nginx service's new version was fine, so it stayed on the bad release while the API went back.

**5. My deploy script would have shipped the bad release again.** It asked Terraform which version was live. After a rollback, Terraform still names the version it *tried* to deploy.

## What I changed
- `deploy.sh` asks ECS what is really running.
- `undo-migration.sh` exists, and says why it has to use the bad image.
- The real prevention is expand/contract: a migration must work with the version already running. Nothing here enforces that yet. A CI job that runs the *previous* version's tests against the *new* schema would.

## Evidence
[Traffic recording](../proof/logs/drill2-bad-release.csv) (8,600 requests) · [summary](../proof/logs/drill2-probe.txt) · [deploy log](../proof/logs/drill2-deploy.txt) · [refused fix](../proof/logs/drill2-hotfix-attempt.txt) · [recovery](../proof/logs/drill2-recovery.txt) · [second run](../proof/README.md)
