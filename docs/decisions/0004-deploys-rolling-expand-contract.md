# 0004: Rolling deploys with circuit breaker; expand/contract migrations

**Status:** accepted

## Decision
ECS rolling update with `minimum_healthy_percent = 100`, `maximum_percent = 200`, and the deployment circuit breaker with `rollback = true`. Not CodeDeploy blue/green.

## Why
Blue/green needs a second target group, listener rules, a CodeDeploy app and deployment group, and AppSpec handling, all for two services. The circuit breaker gives me automatic rollback on failed health checks for free.

## The consequence I have to design for
During a rolling deploy, **old and new task versions serve traffic at the same time against the same database.** And the circuit breaker rolls back the *image*, not the *schema*. So every migration has to work with both the previous and the next version of the code:

1. **Expand:** add the new column or table (nullable, or with a default). Deploy code that writes to both and reads the new one, falling back to the old.
2. **Backfill.**
3. **Contract:** in a *later* release, once no running task uses the old column, drop it.

Migrations run as a one-off ECS task **before** the service update, using the *new* image while the services still run the *old* one. `scripts/deploy.sh` does this with two separate Terraform variables (`migrate_image_tag`, then `image_tag`). If the migration fails, the deploy stops and the old code keeps running.

## Cost of this choice
- Every breaking schema change takes 2–3 releases.
- There's no instant traffic switch-back like blue/green. Rollback means waiting for ECS to replace the tasks.
- No pre-traffic test window on the new version.

## Tested
I broke this rule on purpose, and the circuit breaker did exactly what this record warns about: it rolled back the code and left the schema broken. See [the postmortem](../postmortems/001-rollback-left-schema-broken.md).
