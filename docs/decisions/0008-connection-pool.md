# 0008: 10 database connections per API container

**Status:** accepted

## The limit
I measured `max_connections` on this `db.t4g.micro`: **60** ([proof](../proof/logs/03-database-facts.txt)). RDS itself and the migration task take about 4.

## The maths
A rolling deploy doubles the containers for about a minute, so the worst case isn't "normal" load:

| | Containers | × pool of 10 |
|---|---|---|
| Normal | 2 | 20 |
| **During a deploy** | **4** | **40** |
| 3 per service, during a deploy | 6 | 60: too many |

So **two API containers is the most this database supports at this pool size.** Adding a third would look fine until the next deploy, then fail. A CloudWatch alarm fires above 45.

## To scale past it
Shrink the pool (`db_pool_size`), use a bigger instance, or put RDS Proxy in between. "Just add containers" isn't on that list.
