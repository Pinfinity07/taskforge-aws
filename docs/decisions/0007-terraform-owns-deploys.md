# 0007: Terraform owns everything, including which version is running

**Status:** accepted (replaces an earlier plan where CI owned task definitions)

## Context
Two tools could change the running image: Terraform (which creates the task definition) or a deploy script calling the ECS API. If both do, every `terraform apply` either reverts production to an old image or reports permanent drift.

## Decision
A deploy **is** a `terraform apply -var image_tag=<commit>`. One owner, so `terraform plan` shows any drift.

The exception is an automatic rollback: ECS goes back by itself, while Terraform still records the version it tried to deploy. So `deploy.sh` asks ECS what's running ([postmortem 1](../postmortems/001-rollback-left-schema-broken.md)).

I first planned for CI to own task definitions with `ignore_changes`. That makes sense when a pipeline deploys many times a day and shouldn't hold infrastructure permissions. This environment is created and destroyed by one person in one session, so the split would have added drift for no benefit.

## Cost of this choice
- Whoever deploys needs permission to change infrastructure, not just the app.
- Terraform has to be running for a deploy to happen, and the state lock means one deploy at a time.

## When I'd revisit
As soon as a pipeline or a second person deploys.
