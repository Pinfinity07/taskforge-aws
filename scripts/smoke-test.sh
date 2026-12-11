#!/usr/bin/env bash
# Check the live environment from the outside: does the app work, and is anything
# exposed that shouldn't be?
source "$(dirname "$0")/common.sh"
URL="$(tf output -raw url)"
ALB="$(tf output -raw alb_dns)"
DB="$(tf output -raw db_endpoint)"

get() {
  printf '\n$ curl $URL%s\n' "$1"
  curl -s -w '\n[HTTP %{http_code}, %{time_total}s]\n' "$URL$1"
}
send() {
  printf '\n$ curl -X %s $URL%s -d %s\n' "$1" "$2" "$3"
  curl -s -w '\n[HTTP %{http_code}, %{time_total}s]\n' -X "$1" -H 'content-type: application/json' -d "$3" "$URL$2"
}
# Counts as open only if something answers over HTTP. A bare TCP check (nc) lies on
# networks that accept every port-80 connection themselves; mine reported port 80
# "open" on 203.0.113.1, an address reserved so that it can't exist (ISSUES.md).
port() {
  local code
  code="$(curl -s -m 6 -o /dev/null -w '%{http_code}' "http://$2:$3/" || true)"
  if [ "$code" = 000 ]; then echo "closed  $1 ($2:$3)"; else echo "OPEN    $1 ($2:$3) answered HTTP $code"; fi
}

echo "# Smoke test, $(date '+%F %T %Z')"
echo "URL=$URL"

get /api/ready
send POST /api/tasks '{"title":"Deploy to ECS Fargate","description":"Two AZs, rolling deploys, automatic rollback"}'
send POST /api/tasks '{"title":"Put MySQL in a private subnet"}'
send POST /api/tasks '{"title":"Destroy it all when the demo ends"}'
send PATCH /api/tasks/1 '{"completed":true}'
send POST /api/tasks '{"title":""}'
get /api/tasks

printf '\n## Certificate\n'
HOST="${URL#https://}"
echo | openssl s_client -connect "$HOST:443" -servername "$HOST" 2>/dev/null | openssl x509 -noout -subject -issuer

printf '\n## What can the internet reach? (everything here should be closed)\n'
echo "The load balancer resolves to: $(dig +short "$ALB" | paste -sd' ' -)"
port "load balancer" "$ALB" 80
if nc -z -G 5 "$DB" 3306 >/dev/null 2>&1; then echo "OPEN    database"; else echo "closed  database ($DB:3306)"; fi
TASKS="$(aws ecs list-tasks --cluster task-manager --query taskArns --output text)"
for ENI in $(aws ecs describe-tasks --cluster task-manager --tasks $TASKS --query "tasks[].attachments[].details[?name=='networkInterfaceId'][].value" --output text); do
  IP="$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI" --query 'NetworkInterfaces[0].Association.PublicIp' --output text)"
  port "container, nginx port" "$IP" 80
  port "container, API port" "$IP" 5003
done
