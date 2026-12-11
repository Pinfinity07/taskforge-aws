# 0005: SSM Parameter Store for app secrets

**Status:** accepted

## Decision
App config and the app DB user's password live in **SSM Parameter Store** (SecureString, AWS-managed KMS key). They're injected into containers through the ECS task definition's `secrets` block. The task *execution* role gets `ssm:GetParameters` on `/task-manager/*` only.

The **RDS master password** is the exception. It uses `manage_master_user_password = true`, so RDS generates it, stores it in Secrets Manager and rotates it. That way Terraform never sees it, and it never lands in state.

## Trade-off
| | Parameter Store (standard) | Secrets Manager |
|---|---|---|
| Cost | free | per secret per month + per API call |
| Rotation | none built in, DIY | built in (native for RDS) |
| Cross-account, replication | no | yes |

For a handful of values that don't need rotation, Parameter Store is enough. Paying for one Secrets Manager secret is worth it to keep the master password out of Terraform state.

## How the app's password stays out of Terraform state
Anything a normal Terraform resource creates (like a `random_password`) is stored in plaintext in the state file. So the app password uses two newer features instead: an **ephemeral** `random_password` (exists only during the apply) passed to the SSM parameter's **write-only** argument `value_wo` (sent to AWS, never saved). This is why the project needs Terraform 1.11+.

## Two roles, so the API can't read the master password
Each ECS *execution* role can read only what its own tasks need: the API's role reads the app password, and only the migration task's role reads the RDS master secret.

## Known limitation
Secrets are read **when a task starts**. Rotating the app password means bumping `value_wo_version`, re-running the migration task (which updates the MySQL user) and forcing a new deployment.
