# Decision records

One short record per choice: what I picked, what it costs, and when I'd change my mind.

| # | Decision |
|---|---|
| [0001](0001-compute-fargate.md) | ECS Fargate on ARM, over EC2 or Kubernetes |
| [0002](0002-database-rds-single-az.md) | RDS in one AZ, over a MySQL container or Multi-AZ |
| [0003](0003-networking-no-nat.md) | No NAT gateway, no VPC endpoints |
| [0004](0004-deploys-rolling-expand-contract.md) | Rolling deploys with automatic rollback, expand/contract migrations |
| [0005](0005-secrets-parameter-store.md) | Parameter Store for the app, Secrets Manager only for the RDS master password |
| [0006](0006-health-checks.md) | The load balancer's health check ignores the database |
| [0007](0007-terraform-owns-deploys.md) | A deploy is a `terraform apply` |
| [0008](0008-connection-pool.md) | 10 database connections per container |
| [0009](0009-https-api-gateway.md) | HTTPS through API Gateway, with a private load balancer |
