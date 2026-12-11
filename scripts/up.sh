#!/usr/bin/env bash
# Create the whole environment from nothing (~15 minutes).
source "$(dirname "$0")/common.sh"
TAG="${1:-$(git -C "$ROOT" rev-parse --short HEAD)}"
VARS=(-var "image_tag=$TAG" -var "migrate_image_tag=$TAG")

# The registry has to exist before images can be pushed, and the images before ECS can start.
say "Creating the image registry"
tf apply -auto-approve -input=false "${VARS[@]}" -target=aws_ecr_repository.app
"$ROOT/scripts/push-images.sh" "$TAG"
say "Creating everything else"
tf apply -auto-approve -input=false "${VARS[@]}"
"$ROOT/scripts/migrate.sh"

say "Up"; tf output -raw url; echo
