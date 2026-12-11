#!/usr/bin/env bash
# Build both images and push them to ECR.   usage: push-images.sh <tag>
source "$(dirname "$0")/common.sh"
TAG="$1"
REGISTRY="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.$AWS_REGION.amazonaws.com"

say "Pushing images tagged $TAG"
aws ecr get-login-password | docker login --username AWS --password-stdin "$REGISTRY" >/dev/null
for app in server client; do
  docker build --quiet --platform linux/arm64 --provenance=false -t "$REGISTRY/task-manager/$app:$TAG" "$ROOT/app/$app" >/dev/null
  # Tags are immutable, so re-pushing the same commit is skipped, not an error.
  if aws ecr describe-images --repository-name "task-manager/$app" --image-ids imageTag="$TAG" >/dev/null 2>&1; then
    echo "$app:$TAG is already in ECR"
  else
    docker push --quiet "$REGISTRY/task-manager/$app:$TAG"
  fi
done
