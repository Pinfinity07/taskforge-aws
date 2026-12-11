#!/usr/bin/env bash
# Delete the whole environment, then prove that nothing is left to bill.
source "$(dirname "$0")/common.sh"
say "Destroying everything"
tf destroy -auto-approve -input=false -var image_tag=none -var migrate_image_tag=none | grep -E "Destruction complete|^Destroy|Error" || true
"$ROOT/scripts/check-leftovers.sh"
