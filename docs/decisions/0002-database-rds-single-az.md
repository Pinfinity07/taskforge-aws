# 0002: RDS MySQL, single-AZ

**Status:** accepted

## Context
In the first version, MySQL ran in a container with a Docker volume, on the same EC2 host as the app. If that host or its disk died, the data was gone. There were no automated backups.

## Decision
RDS MySQL 8.4 on `db.t4g.micro`, **single-AZ**, private subnets only, automated backups. The free plan allows **1 day**; I wanted 7, and AWS rejected it. The environment is created and destroyed every session to keep cost near zero, so deletion protection is off and there's no final snapshot. Production would turn both on.

## Why not Multi-AZ
Multi-AZ roughly doubles the instance cost. For a portfolio app with no real users, that money doesn't buy anything I can demonstrate. It's a deliberate budget choice, not an oversight.

## The exact risk I'm accepting
- **AZ or instance failure:** the DB is unavailable until AWS recovers the instance or I restore from a snapshot. App tasks in the other AZ stay up but return errors.
- **RPO:** up to ~5 minutes, according to AWS (point-in-time restore). I haven't measured it.
- **RTO:** not measured. Creating an instance took 8 minutes here, so a restore is at least that, plus repointing the app.
- Maintenance windows cause a short outage.

## Upgrade path
Set `multi_az = true` in Terraform. AWS builds a standby in the other AZ from a snapshot, with a short I/O pause. After that, failover is automatic (DNS flip, typically 1–2 min) and the app needs no changes because the endpoint stays the same. Check that the app's DB pool reconnects after failover.
