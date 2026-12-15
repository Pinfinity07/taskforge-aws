# Proof

The environment is deleted after each session, so this is the record. Times are IST. There were two sessions:

- **11 December 2026:** built it, ran every drill, deleted and rebuilt it. The logs, request recordings and CloudWatch graphs are from this one, unless marked otherwise. The project was still called `task-manager`.
- **15 December 2026:** rebuilt it as `taskforge`, shipped the same bad release again and took the screenshots. It failed the same way.

In both, the AWS account ID is replaced with `111122223333`. Versions like `bd93384` are the commit IDs at recording time. Hiding the account ID rewrote the older history, so the ones from 11 December don't match the commits here.

## The bad release

**1. New containers fail.** The load balancer can't reach them on port 5003.
![ECS events: port 5003 is unhealthy](screenshots/ecs-bad-release-failing.png)

**2. ECS gives up and rolls back** by itself after 3 failures.
![ECS: rolled back because the circuit breaker threshold was exceeded](screenshots/ecs-circuit-breaker-rollback.png)

**3. The app still can't save.** The rollback didn't undo the database change.
![The app showing "Failed to update task"](screenshots/app-broken-after-rollback.png)

**4. Only this alarm noticed.**
![CloudWatch: the 5xx alarm is firing, five others are OK](screenshots/cloudwatch-alarm-firing.png)

**5. The containers afterwards:** four running, plus stopped ones from the bad release.
![ECS task list](screenshots/ecs-tasks-running.png)

## The setup

**The app**
![The app](screenshots/app-live.png)

**The network:** public and private subnets in two zones. Only the public ones have a route to the internet.
![VPC resource map](screenshots/vpc-resource-map.png)

**The database**
![RDS summary](screenshots/rds.png)

**After the final delete:** nothing left.
![ECS with no clusters](screenshots/ecs-after-delete.png)

## The 11 December session in CloudWatch
**Requests and errors.** Orange is errors: the long block is the bad release, the dot near 19:00 is the database reboot.
![Requests and errors](screenshots/cloudwatch-requests-and-errors.png)

**Healthy containers.** The two peaks at 4 are normal releases, with old and new running side by side.
![Healthy and unhealthy containers](screenshots/cloudwatch-healthy-tasks.png)

**Response time (p95)**
![Response time](screenshots/cloudwatch-response-time.png)

**Database**
![Database CPU and connections](screenshots/cloudwatch-database.png)

## Logs
| | |
|---|---|
| First build | [two failed attempts](logs/01-first-apply-failed.log) ([second](logs/01-second-apply-failed.log)), then [the one that worked](logs/01-up.log) |
| Does it work, what's exposed | [smoke test](logs/02-smoke-test.txt) |
| Database settings | [limits, encryption, permissions](logs/03-database-facts.txt) |
| Delete and rebuild | [deleted](logs/04-down-first.txt) · [rebuilt](logs/05-rebuild-from-nothing.log) |
| Final delete | [log](logs/06-final-destroy.txt) |
| Drill 1: normal release | [summary](logs/drill1-probe.txt) · [deploy](logs/drill1-deploy.txt) · [every request](logs/drill1-normal-release.csv) |
| Drill 2: bad release | [summary](logs/drill2-probe.txt) · [deploy](logs/drill2-deploy.txt) · [refused fix](logs/drill2-hotfix-attempt.txt) · [recovery](logs/drill2-recovery.txt) · [every request](logs/drill2-bad-release.csv) |
| Drill 3: kill a container | [log](logs/drill3-kill-task-on-inactive-revision.txt) |
| Drill 4: reboot the database | [summary](logs/drill4-probe.txt) · [timeline](logs/drill4-timeline.txt) · [every request](logs/drill4-db-reboot.csv) |
| **15 December:** rebuild as `taskforge` | [build](logs/run2-01-up.log) · [smoke test](logs/run2-02-smoke-test.txt) |
| **15 December:** bad release again | [summary](logs/run2-drill-probe.txt) · [deploy](logs/run2-drill-deploy.txt) · [refused fix](logs/run2-drill-hotfix-attempt.txt) · [recovery](logs/run2-drill-recovery.txt) · [every request](logs/run2-drill-bad-release.csv) |
| **15 December:** final delete | [log](logs/run2-03-final-destroy.txt) |
