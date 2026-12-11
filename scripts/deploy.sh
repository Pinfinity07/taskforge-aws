#!/usr/bin/env bash
# Release a new version: push images -> migrate -> rolling update -> check what is really running.
source "$(dirname "$0")/common.sh"
NEW="${1:-$(git -C "$ROOT" rev-parse --short HEAD)}"
OLD="$(tf output -raw image_tag)"

[ -n "${SKIP_PUSH:-}" ] || "$ROOT/scripts/push-images.sh" "$NEW"

# Migrate with the NEW image while the services still run the OLD one. If the
# migration fails, the script stops here and users never notice.
say "Migrating with $NEW (services stay on $OLD)"
tf apply -auto-approve -input=false -var "image_tag=$OLD" -var "migrate_image_tag=$NEW" | grep -E "^Apply|^Error"
"$ROOT/scripts/migrate.sh"

say "Rolling out $NEW"
tf apply -auto-approve -input=false -var "image_tag=$NEW" -var "migrate_image_tag=$NEW" | grep -vE "Refreshing|Reading|Read complete"

say "Checking the live version"
LIVE="$(curl -sf "$(tf output -raw url)/api/ready" | jq -r .version)"
echo "wanted $NEW, live $LIVE"
[ "$LIVE" = "$NEW" ] || { echo "ROLLED BACK: ECS put $LIVE back because $NEW never became healthy" >&2; exit 1; }
