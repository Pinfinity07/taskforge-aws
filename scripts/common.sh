# Sourced by the other scripts.
set -euo pipefail
export AWS_PAGER="" AWS_REGION="${AWS_REGION:-ap-south-1}"
PROJECT=taskforge # must match var.project in infra/variables.tf
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tf() { terraform -chdir="$ROOT/infra" "$@"; }
say() { printf '\n\033[1m==> %s  (%s)\033[0m\n' "$*" "$(date +%H:%M:%S)"; }

# Fail in one second, not halfway through a 10-minute apply.
aws sts get-caller-identity >/dev/null || { echo "Not signed in to AWS. Run: aws login" >&2; exit 1; }
