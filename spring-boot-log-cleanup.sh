#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Usage: spring-boot-log-cleanup.sh --log-dir DIRECTORY [--retention-days N] [--dry-run]

Delete Spring Boot log files older than the retention period. Log files are
files named *.log or *.log.* (including compressed rotated logs).
USAGE
}

fail() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

log_dir=""
retention_days=15
dry_run=false

while (($#)); do
  case "$1" in
    --log-dir)
      (($# >= 2)) || fail "--log-dir requires a value."
      log_dir="$2"
      shift 2
      ;;
    --retention-days)
      (($# >= 2)) || fail "--retention-days requires a value."
      retention_days="$2"
      shift 2
      ;;
    --dry-run)
      dry_run=true
      shift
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

[[ -n "$log_dir" ]] || fail "Set --log-dir to the Spring Boot log directory."
[[ -d "$log_dir" ]] || fail "Log directory does not exist or is not a directory: $log_dir"
log_dir="$(cd -- "$log_dir" && pwd -P)" ||
  fail "Unable to resolve log directory: $log_dir"
[[ "$log_dir" != "/" ]] || fail "Refusing to scan the filesystem root."
[[ "$retention_days" =~ ^[0-9]{1,5}$ ]] &&
  ((10#$retention_days >= 1 && 10#$retention_days <= 36500)) ||
  fail "--retention-days must be an integer from 1 to 36500."

cutoff_minutes=$((10#$retention_days * 1440))
if "$dry_run"; then
  printf 'Dry run: log files older than %s days in %s:\n' "$retention_days" "$log_dir"
else
  printf 'Removing log files older than %s days in %s:\n' "$retention_days" "$log_dir"
fi

find "$log_dir" -type f \( -name '*.log' -o -name '*.log.*' \) \
  -mmin "+$cutoff_minutes" -print0 |
  while IFS= read -r -d '' file; do
    if "$dry_run"; then
      printf 'Would remove: %s\n' "$file"
    else
      rm -- "$file"
      printf 'Removed: %s\n' "$file"
    fi
  done
