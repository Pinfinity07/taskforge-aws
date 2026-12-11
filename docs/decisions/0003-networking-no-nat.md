# 0003: No NAT gateway; tasks in public subnets; ECR for images

**Status:** accepted

## Context
Fargate tasks need outbound access to pull images and read SSM parameters, and to ship logs to CloudWatch. The usual setup puts tasks in private subnets behind a NAT gateway.

## Options (Mumbai list prices, from the AWS pricing API)
| Option | Per hour | Per month | Notes |
|---|---|---|---|
| NAT gateway, 1 AZ | $0.056 + data | ~$41 | More than half the cost of everything else combined. Also a single-AZ dependency. |
| NAT gateway, 2 AZ | $0.112 + data | ~$82 | The "correct" highly available version |
| VPC endpoints | $0.13 | ~$95 | 5 endpoints × 2 AZs × $0.013. **More than a NAT**, despite usually being sold as the cheap option. |
| **Public IP per task** | **$0.02** | **~$15** | 4 tasks × $0.005. Security comes from security groups, not routing. |

## Decision
ECS tasks run in **public subnets with `assign_public_ip = true`**. The task SG allows inbound **only from the ALB SG**, and I [tested that from the internet](../proof/logs/02-smoke-test.txt). RDS stays in private subnets with no route to the internet, and its SG allows 3306 only from the server task SG.

Images move to **ECR**: the task execution role pulls them over IAM, so there's no registry credential to store. (The first version used GHCR. Pulling private GHCR images from ECS needs `repositoryCredentials` with a stored token.) ECR is also the only option if I ever move to private subnets with endpoints.

## Cost of this choice
- Tasks have public IPs. Even though the SG blocks inbound, it's one misconfigured SG rule away from exposure. Defence in depth is weaker than private subnets.
- Outbound traffic is limited to port 443 by egress rules, but to any address. Endpoints would let me narrow it to specific AWS services.
- Every task pays for a public IPv4.

## When I'd revisit
Compliance requirements, more services (endpoint cost is fixed and gets shared), or heavy outbound traffic. Then: private subnets + endpoints, or private subnets + NAT.
