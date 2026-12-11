# 0006: ALB health check doesn't depend on the database

**Status:** accepted

## Decision
The ALB target group checks `GET /api/health`, which returns 200 without touching MySQL. A separate `GET /api/ready` pings the DB, and the deploy script and humans use it.

## Why
If the health check queried the DB, a database outage would mark **every** task unhealthy. ECS would then kill and replace them in a loop, turning "DB down" into "DB down + tasks flapping + no clear error page". A shallow check keeps the tasks up and lets them return a clean 5xx, which the ALB 5xx alarm catches.

## Cost of this choice
A task with a broken DB connection (wrong credentials, exhausted pool) still passes the health check and gets traffic. The circuit breaker won't catch a deploy that breaks only DB access. The `/api/ready` check in the deploy script covers that gap.

## Tested
I rebooted the database under traffic. ECS replaced no containers, and the app recovered by itself in 13 seconds. See [postmortem 2](../postmortems/002-database-reboot.md).
