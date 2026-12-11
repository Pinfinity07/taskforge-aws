# Postmortem 2: rebooting the database under traffic

**What:** a forced RDS reboot, 11 December 2026. **Impact:** 13 seconds of errors, then it recovered with nobody touching it.

## What happened
| | Sent | Failed |
|---|---|---|
| Reads | 955 | 54 |
| Saves | 477 | 27 |
| `/api/ready` (checks the database) | 238 | 14 |
| Page loads | 238 | **0** |

Failures ran from 25.7s to 39.0s into the recording. **ECS replaced no containers**: both API tasks kept running, and the connection pool reconnected by itself.

## Why that last part matters
The load balancer checks `/api/health`, which deliberately doesn't touch the database ([ADR 0006](../decisions/0006-health-checks.md)). `/api/ready` does, and it failed 14 times in those 13 seconds. Had the load balancer used that one, three failed checks in a row would have marked **every** API container unhealthy at once, and a slightly longer reboot would have had ECS destroying working containers over a problem that fixes itself.

## What it doesn't prove
A reboot is the gentle case. Losing the whole AZ would take the database down until AWS recovers it or I restore a backup, because it's single-AZ ([ADR 0002](../decisions/0002-database-rds-single-az.md)). I haven't tested a restore.

## Evidence
[Traffic recording](../proof/logs/drill4-db-reboot.csv) · [summary](../proof/logs/drill4-probe.txt)
