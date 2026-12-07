#!/usr/bin/env bash
#
# Runs `rails clinic_locations:add` as a one-off ECS task from the latest revision
# of the migrate task definition: the image of the last deploy started, even one
# that failed or was rolled back. Without APPLY=true it's a dry run.
#
# The AWS caller needs ecs:DescribeTaskDefinition, ecs:DescribeServices, ecs:RunTask,
# ecs:DescribeTasks, iam:PassRole on the migrate task's roles, and logs:FilterLogEvents
# on its log group.

set -euo pipefail

log() { echo "==> $*" >&2; }
die() { echo "ERROR: $*" >&2; exit 1; }

clinics_file="${1:?usage: $0 CLINICS_JSON_FILE}"
TASK_TIMEOUT_SECONDS="${TASK_TIMEOUT_SECONDS:-600}"

missing=()
for var in AWS_REGION ECR_REPOSITORY_URI ECS_CLUSTER_ARN API_SERVICE_ARN MIGRATE_TASK_DEFINITION_ARN \
  MIGRATE_SUBNET_IDS MIGRATE_SECURITY_GROUP_IDS MIGRATE_ASSIGN_PUBLIC_IP; do
  [[ -n "${!var:-}" ]] || missing+=("$var")
done
(( ${#missing[@]} == 0 )) || die "set these in the environment: ${missing[*]}"
[[ "$MIGRATE_ASSIGN_PUBLIC_IP" == ENABLED || "$MIGRATE_ASSIGN_PUBLIC_IP" == DISABLED ]] ||
  die "MIGRATE_ASSIGN_PUBLIC_IP must be ENABLED or DISABLED"
[[ "$TASK_TIMEOUT_SECONDS" =~ ^[1-9][0-9]*$ ]] ||
  die "TASK_TIMEOUT_SECONDS must be a whole number of seconds, without a leading zero"
# As in deploy-api.sh: these end up in AWS CLI arguments, the network ones as
# shorthand syntax, so only the expected shapes get through.
[[ "${MIGRATE_SUBNET_IDS// /}" =~ ^subnet-[0-9a-f]+(,subnet-[0-9a-f]+)*$ ]] ||
  die "MIGRATE_SUBNET_IDS must be comma-separated subnet-... IDs"
[[ "${MIGRATE_SECURITY_GROUP_IDS// /}" =~ ^sg-[0-9a-f]+(,sg-[0-9a-f]+)*$ ]] ||
  die "MIGRATE_SECURITY_GROUP_IDS must be comma-separated sg-... IDs"
for var in ECS_CLUSTER_ARN API_SERVICE_ARN MIGRATE_TASK_DEFINITION_ARN; do
  [[ "${!var}" =~ ^arn:aws:ecs:[a-z0-9-]+:[0-9]{12}:[a-z-]+/[A-Za-z0-9_./:-]+$ ]] ||
    die "$var must be an ECS ARN"
done
[[ "$ECR_REPOSITORY_URI" =~ ^[0-9]{12}\.dkr\.ecr\.[a-z0-9-]+\.amazonaws\.com/[a-z0-9._/-]+$ ]] ||
  die "ECR_REPOSITORY_URI must look like <account>.dkr.ecr.<region>.amazonaws.com/<repo>"

export AWS_REGION AWS_DEFAULT_REGION="$AWS_REGION" AWS_DEFAULT_OUTPUT=json AWS_PAGER=""

family="${MIGRATE_TASK_DEFINITION_ARN##*/}"
family="${family%%:*}"
definition="$(aws ecs describe-task-definition --task-definition "$family" --query taskDefinition)" ||
  die "could not read task definition $family"
task_definition="$(jq -r .taskDefinitionArn <<<"$definition")"
container="$(jq -r --arg repo "$ECR_REPOSITORY_URI:" \
  'first(.containerDefinitions[] | select(.image | startswith($repo))) | .name' <<<"$definition")"
[[ -n "$container" && "$container" != null ]] ||
  die "no container in $task_definition runs an image from $ECR_REPOSITORY_URI"
image="$(jq -r --arg name "$container" '.containerDefinitions[] | select(.name == $name) | .image' <<<"$definition")"
log "Using $task_definition, image ${image##*:}"

# During a deploy, or after a failed one, the latest migrate revision has a newer
# image than the api runs, and migrations may still be running.
api_task_definition="$(aws ecs describe-services --cluster "$ECS_CLUSTER_ARN" --services "$API_SERVICE_ARN" \
  --query 'services[0].taskDefinition' --output text)"
[[ "$api_task_definition" == arn:* ]] || die "could not find the task definition of $API_SERVICE_ARN"
api_image="$(aws ecs describe-task-definition --task-definition "$api_task_definition" --query taskDefinition |
  jq -r --arg repo "$ECR_REPOSITORY_URI:" 'first(.containerDefinitions[] | select(.image | startswith($repo))) | .image')"
[[ "$api_image" == "$image" ]] ||
  die "the api runs ${api_image##*:} but the latest migrate revision has ${image##*:}: a deploy is in progress or failed; run this once the api runs the same image"

dry_run=1
[[ "${APPLY:-false}" == true ]] && dry_run=0
update_existing=0
[[ "${UPDATE_EXISTING:-false}" == true ]] && update_existing=1

overrides="$(jq -nc --arg name "$container" --rawfile clinics "$clinics_file" \
  --arg dry_run "$dry_run" --arg update_existing "$update_existing" \
  --arg actor "${CLINIC_LOCATIONS_ACTOR:-clinic-locations workflow}" '
  {containerOverrides: [{
    name: $name,
    command: ["bundle", "exec", "rails", "clinic_locations:add"],
    environment: [
      {name: "CLINIC_LOCATIONS_JSON", value: $clinics},
      {name: "DRY_RUN", value: $dry_run},
      {name: "UPDATE_EXISTING", value: $update_existing},
      {name: "CLINIC_LOCATIONS_ACTOR", value: $actor}
    ]
  }]}')"
# ECS rejects overrides over 8192 characters.
(( ${#overrides} <= 8192 )) || die "the clinics list is too long for one run; split it"

started_by="clinic-locations-${GITHUB_RUN_ID:-manual}"
log "Starting the task ($([[ $dry_run == 1 ]] && echo 'dry run' || echo 'saving changes'))"
run_output="$(
  aws ecs run-task \
    --cluster "$ECS_CLUSTER_ARN" \
    --launch-type FARGATE \
    --task-definition "$task_definition" \
    --count 1 \
    --started-by "$started_by" \
    --overrides "$overrides" \
    --network-configuration "awsvpcConfiguration={subnets=[${MIGRATE_SUBNET_IDS// /}],securityGroups=[${MIGRATE_SECURITY_GROUP_IDS// /}],assignPublicIp=$MIGRATE_ASSIGN_PUBLIC_IP}"
)"
task_arn="$(jq -r '.tasks[0].taskArn // empty' <<<"$run_output")"
if [[ -z "$task_arn" ]]; then
  jq '.failures' <<<"$run_output" >&2
  die "run-task did not start the task"
fi

log "Waiting for $task_arn to stop (timeout ${TASK_TIMEOUT_SECONDS}s)"
deadline=$((SECONDS + TASK_TIMEOUT_SECONDS))
last_status=""
while :; do
  task="$(aws ecs describe-tasks --cluster "$ECS_CLUSTER_ARN" --tasks "$task_arn" --query 'tasks[0]')"
  status="$(jq -r '.lastStatus // "UNKNOWN"' <<<"$task")"
  if [[ "$status" != "$last_status" ]]; then
    log "Task is $status"
    last_status="$status"
  fi
  [[ "$status" == STOPPED ]] && break
  (( SECONDS < deadline )) || die "task still $status after ${TASK_TIMEOUT_SECONDS}s and was left running: $task_arn"
  sleep 5
done

# This repo is public: only the task's report lines are shown here; errors and
# backtraces stay in CloudWatch.
task_id="${task_arn##*/}"
read -r log_group log_stream < <(
  jq -r --arg name "$container" --arg id "$task_id" '
    .containerDefinitions[] | select(.name == $name) | .logConfiguration.options
    | "\(.["awslogs-group"]) \(.["awslogs-stream-prefix"])/\($name)/\($id)"' <<<"$definition"
)
log "Full report: CloudWatch log group $log_group, stream $log_stream"
# CloudWatch can take a few seconds to return a stopped task's last lines.
summary=""
for _ in 1 2 3 4 5 6; do
  summary="$(aws logs filter-log-events --log-group-name "$log_group" --log-stream-names "$log_stream" \
    --filter-pattern '?"clinic_locations:" ?"invalid:" ?"created:" ?"updated:" ?"unchanged:" ?"conflict:"' \
    --query 'events[].message' --output text 2>/dev/null)" || summary=""
  [[ "$summary" == *clinic_locations:* ]] && break
  sleep 5
done
if [[ "$summary" == *clinic_locations:* ]]; then
  summary="$(tr '\t' '\n' <<<"$summary")"
  echo "$summary"
  [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && printf '```\n%s\n```\n' "$summary" >> "$GITHUB_STEP_SUMMARY"
fi

# A null exitCode means the container never ran (e.g. image pull or secrets fetch failed).
failed="$(jq -r '.containers[] | select(.exitCode != 0)
  | "\(.name): exitCode=\(.exitCode // "none") \(.reason // "")"' <<<"$task")"
if [[ -n "$failed" ]]; then
  echo "$failed" >&2
  jq -r '"stopCode=\(.stopCode // "") stoppedReason=\(.stoppedReason // "")"' <<<"$task" >&2
  die "the task failed; nothing was saved"
fi
# The task prints a summary on every completed run, so without one it can't be
# trusted to have run (e.g. an entryPoint that swallows the command exits 0).
[[ "$summary" == *clinic_locations:* ]] ||
  die "the task exited 0 but its summary wasn't found in CloudWatch, so it may not have run; check the log there"
log "Done"
