# TaskForge

A small task app (React, Express, MySQL) running on **ECS Fargate, RDS and API Gateway**, built entirely with Terraform. The app is simple on purpose. The project is about what's around it: networking, deploys, secrets, monitoring, and **what happens when things break**.

**It isn't running right now.** It costs about $0.10 an hour, so I create it, use it and delete it. Everything below was recorded from the real thing.

![The app running on AWS](docs/proof/screenshots/app-live.png)

## What I measured

| Test | Result |
|---|---|
| **Normal release under traffic** | 2,627 requests, **0 failed**. Old and new versions served side by side for 77 seconds. |
| **Bad release** | ECS rolled it back by itself, **and saves stayed broken for 13 minutes** anyway. [Why](docs/postmortems/001-rollback-left-schema-broken.md) |
| **Killed a container** | Replaced and taking traffic in about 30 seconds |
| **Rebooted the database** | 13 seconds of errors, no containers restarted, recovered by itself. [Details](docs/postmortems/002-database-reboot.md) |
| **Deleted and rebuilt everything** | 69 resources deleted in 5 minutes, rebuilt and serving in 12½ ([log](docs/proof/logs/05-rebuild-from-nothing.log)) |

The bad release is the part worth reading: the automatic rollback did its job and the app was still down.

![ECS rolling back a failed release](docs/proof/screenshots/ecs-circuit-breaker-rollback.png)

## Architecture

```mermaid
flowchart TB
    user([Browser]) -->|HTTPS| gw[API Gateway<br/>rate limited]
    subgraph vpc["VPC, two availability zones"]
        gw -->|VPC link| alb[Private load balancer]
        alb -->|"/"| web[nginx + React<br/>2 Fargate containers]
        alb -->|"/api/*"| api[Express API<br/>2 Fargate containers]
        api -->|"TLS, port 3306"| db[("RDS MySQL 8.4<br/>private subnets")]
    end
    ssm[Parameter Store] -.->|database password| api
    ecr[ECR] -.->|images| web & api
    api -.-> cw[CloudWatch<br/>logs, 6 alarms, dashboard]
```

Only API Gateway accepts connections from the internet. Each layer accepts traffic only from the one before it, and I [checked that from outside](docs/proof/logs/02-smoke-test.txt).

The API's database user can't create or drop tables. Only the migration task can, and only it can read the master password.

## Run it

You need an AWS account, Terraform 1.11+, Docker, Node 22 and `jq`.

```bash
terraform -chdir=infra/bootstrap init && terraform -chdir=infra/bootstrap apply  # once: the state bucket
terraform -chdir=infra init -backend-config="bucket=$(terraform -chdir=infra/bootstrap output -raw state_bucket)"
scripts/up.sh          # create everything
scripts/smoke-test.sh  # does it work, and is anything exposed?
scripts/deploy.sh      # ship the current commit
scripts/down.sh        # delete everything, then check that nothing is left
```

Everything is named `taskforge-*`. The recorded logs and screenshots show the earlier name, `task-manager`.

**Locally**, without AWS: `docker compose -f app/compose.yml up --build`, then open http://localhost:8080.

## What it costs

| Mumbai list price, while it's up | Per hour |
|---|---|
| 4 Fargate containers (ARM) | $0.029 |
| Load balancer | $0.024 |
| RDS db.t4g.micro + 20 GB | $0.025 |
| 4 public IPv4 addresses | $0.020 |
| **Total** | **about $0.10** ($72 a month if left on) |

No NAT gateway, which alone would add $41 a month ([why](docs/decisions/0003-networking-no-nat.md)).

## What's not production-ready

- **One database, one zone.** If that zone fails, the app is down until it's back. Backups are kept for 1 day, the free plan's limit, and I haven't tested a restore.
- **API Gateway to the load balancer is plain HTTP**, inside the VPC. Encrypting it needs a domain.
- **Migrations aren't checked for safety.** Postmortem 1 could happen again; only a rule prevents it.
- **Deploys run from my laptop**, signed in as the account's root user. A real setup needs a pipeline with its own limited role.
- **Alarms don't email anyone** unless you set `alarm_email`.

## More

- [Issues I hit](docs/ISSUES.md)
- Postmortems: [the rollback that didn't help](docs/postmortems/001-rollback-left-schema-broken.md) · [rebooting the database](docs/postmortems/002-database-reboot.md)
- [Decision records](docs/decisions/): what I picked, what it costs, when I'd change my mind
- [Proof](docs/proof/): screenshots, logs and raw request recordings

| `app/` | `infra/` | `scripts/` | `drills/` |
|---|---|---|---|
| React client, Express API | Terraform | Create, deploy, delete | Traffic recorder and a broken release |
