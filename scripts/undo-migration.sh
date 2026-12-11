#!/usr/bin/env bash
# Undo the last database migration batch after a bad release was rolled back.
#   usage: undo-migration.sh <tag of the BAD release>
#
# It has to run from the bad image. ECS rolled the code back, but the database still
# lists the bad migration, and only the bad image contains that file. The good image
# can't migrate in either direction: Knex stops with "migration directory is corrupt".
# That also blocks every later deploy until this has been run.
source "$(dirname "$0")/common.sh"
BAD="$1"
LIVE="$(aws ecs describe-task-definition --query 'taskDefinition.containerDefinitions[0].image' --output text --task-definition \
  "$(aws ecs describe-services --cluster task-manager --services server --query 'services[0].taskDefinition' --output text)" | sed 's/.*://')"

say "Undoing the last migration from $BAD (services stay on $LIVE)"
tf apply -auto-approve -input=false -var "image_tag=$LIVE" -var "migrate_image_tag=$BAD" | grep -E "^Apply|Error"
"$ROOT/scripts/migrate.sh" npx knex migrate:rollback
echo "Now ship a good release: scripts/deploy.sh"
