#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Usage: alb-target-health-watch.sh --target-group-arn ARN [--interval-seconds N]

Poll an Application Load Balancer target group's health using AWS CLI.
Requires AWS credentials with elasticloadbalancing:DescribeTargetHealth.
USAGE
}

fail() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

target_group_arn=""
interval_seconds=5

while (($#)); do
  case "$1" in
    --target-group-arn)
      (($# >= 2)) || fail "--target-group-arn requires a value."
      target_group_arn="$2"
      shift 2
      ;;
    --interval-seconds)
      (($# >= 2)) || fail "--interval-seconds requires a value."
      interval_seconds="$2"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      fail "Unknown argument: $1"
      ;;
  esac
done

[[ -n "$target_group_arn" ]] || fail "Set --target-group-arn."
[[ "$interval_seconds" =~ ^[0-9]{1,4}$ ]] &&
  ((10#$interval_seconds >= 1 && 10#$interval_seconds <= 3600)) ||
  fail "--interval-seconds must be a positive integer."
command -v aws >/dev/null 2>&1 || fail "Required command not found: aws."

printf 'Watching target group %s every %ss; press Ctrl-C to stop.\n' \
  "$target_group_arn" "$interval_seconds"

while true; do
  timestamp="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  targets="$(aws elbv2 describe-target-health \
    --target-group-arn "$target_group_arn" \
    --query 'TargetHealthDescriptions[*].[Target.Id,Target.Port,TargetHealth.State,TargetHealth.Reason,TargetHealth.Description]' \
    --output text)" || fail "Unable to retrieve target health for $target_group_arn."

  if [[ -z "$targets" || "$targets" == "None" ]]; then
    printf '%s no registered targets\n' "$timestamp"
  else
    while IFS=$'\t' read -r target_id port state reason description; do
      printf '%s target=%s:%s state=%s reason=%s description=%s\n' \
        "$timestamp" "${target_id:-unknown}" "${port:-unknown}" \
        "${state:-unknown}" "${reason:-none}" "${description:-none}"
    done <<< "$targets"
  fi

  sleep "$interval_seconds"
done
