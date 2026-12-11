#!/usr/bin/env bash
# Run the one-off migration task on Fargate and wait for it.
#   usage: migrate.sh [command...]     default: npm run db:setup
# The database has no public address, so migrations have to run inside the VPC.
source "$(dirname "$0")/common.sh"
OUT="$(tf output -json migrate)"; get() { jq -r ".$1" <<<"$OUT"; }
OVERRIDES='{}'
[ $# -gt 0 ] && OVERRIDES="$(jq -nc '{containerOverrides:[{name:"migrate",command:$ARGS.positional}]}' --args -- "$@")"

say "Running migration task: ${*:-npm run db:setup}"
TASK="$(aws ecs run-task --cluster "$(get cluster)" --task-definition "$(get task_definition)" --launch-type FARGATE \
  --overrides "$OVERRIDES" --query 'tasks[0].taskArn' --output text \
  --network-configuration "awsvpcConfiguration={subnets=[$(get subnets)],securityGroups=[$(get security_group)],assignPublicIp=ENABLED}")"
aws ecs wait tasks-stopped --cluster "$(get cluster)" --tasks "$TASK"

aws logs get-log-events --log-group-name "$(get log_group)" --log-stream-name "migrate/migrate/${TASK##*/}" \
  --query 'events[].message' --output json 2>/dev/null | jq -r '.[]' | grep -v '^npm notice' || true
CODE="$(aws ecs describe-tasks --cluster "$(get cluster)" --tasks "$TASK" --query 'tasks[0].containers[0].exitCode' --output text)"
[ "$CODE" = 0 ] || { echo "Migration FAILED (exit code $CODE): $(aws ecs describe-tasks --cluster "$(get cluster)" --tasks "$TASK" --query 'tasks[0].stoppedReason' --output text)" >&2; exit 1; }
echo "Migration finished"
