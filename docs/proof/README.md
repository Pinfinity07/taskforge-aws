# Proof

The environment is deleted after each session, so this is the record. Times are IST, 11 December 2026.

Before publishing I changed two things here: the AWS account ID is replaced with `111122223333`, and the project has been renamed from `task-manager` to `taskforge`, which is the name these recordings still show. Versions like `bd93384` are the commit IDs at recording time. Masking the account ID rewrote the history, so they no longer match the commits here.

## Screenshots
| | |
|---|---|
| **Four containers running**, and stopped ones from the failed release <br> ![](screenshots/ecs-tasks-running.png) | **The failed release.** The load balancer reports port 5003 unhealthy <br> ![](screenshots/ecs-bad-release-failing.png) |
| **ECS gives up and rolls back** after 4 failed containers <br> ![](screenshots/ecs-circuit-breaker-rollback.png) | **The app after the rollback.** Still can't save <br> ![](screenshots/app-broken-after-rollback.png) |
| **The alarm that noticed** <br> ![](screenshots/cloudwatch-alarm-firing.png) | **The network** <br> ![](screenshots/vpc-resource-map.png) |
| **The database** <br> ![](screenshots/rds.png) | **The app** <br> ![](screenshots/app-live.png) |

## The session in CloudWatch
Orange is errors: the long block is the bad release, the dot near 19:00 is the database reboot.

![](screenshots/cloudwatch-requests-and-errors.png)

Also: [response time](screenshots/cloudwatch-response-time.png) · [healthy containers](screenshots/cloudwatch-healthy-tasks.png) · [database](screenshots/cloudwatch-database.png)

## Logs
| | |
|---|---|
| First build | [two failed attempts](logs/01-first-apply-failed.log) ([second](logs/01-second-apply-failed.log)), then [the one that worked](logs/01-up.log) |
| Does it work, what's exposed | [smoke test](logs/02-smoke-test.txt) |
| Database settings | [limits, encryption, permissions](logs/03-database-facts.txt) |
| Delete and rebuild | [deleted](logs/04-down-first.txt) · [rebuilt](logs/05-rebuild-from-nothing.log) |
| Final delete | [log](logs/06-final-destroy.txt) · [empty ECS console](screenshots/ecs-after-delete.png) |
| Drill 1: normal release | [summary](logs/drill1-probe.txt) · [deploy](logs/drill1-deploy.txt) · [every request](logs/drill1-normal-release.csv) |
| Drill 2: bad release | [summary](logs/drill2-probe.txt) · [deploy](logs/drill2-deploy.txt) · [refused fix](logs/drill2-hotfix-attempt.txt) · [recovery](logs/drill2-recovery.txt) · [every request](logs/drill2-bad-release.csv) |
| Drill 3: kill a container | [log](logs/drill3-kill-task-on-inactive-revision.txt) |
| Drill 4: reboot the database | [summary](logs/drill4-probe.txt) · [timeline](logs/drill4-timeline.txt) · [every request](logs/drill4-db-reboot.csv) |
