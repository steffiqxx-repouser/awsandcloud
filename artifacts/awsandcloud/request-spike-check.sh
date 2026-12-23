#!/usr/bin/env bash
set -Eeuo pipefail

# Alert when the increase is at least this large and exceeds this multiplier.
SPIKE_FACTOR=1.5
MIN_INCREASE=100

# Cloud deployment example: Application Load Balancer request count.
CLOUD_NAMESPACE="AWS/ApplicationELB"
CLOUD_METRIC="RequestCount"
CLOUD_DIMENSIONS=("Name=LoadBalancer,Value=app/REPLACE_WITH_LOAD_BALANCER")

# Kubernetes: configure the custom CloudWatch HTTP-request metric you publish.
K8S_NAMESPACE="REPLACE_WITH_K8S_METRIC_NAMESPACE"
K8S_METRIC="REPLACE_WITH_K8S_REQUEST_METRIC"
K8S_DIMENSIONS=("Name=ClusterName,Value=REPLACE_WITH_CLUSTER")

for value in "$CLOUD_NAMESPACE" "$CLOUD_DIMENSIONS" \
             "$K8S_NAMESPACE" "$K8S_METRIC" "$K8S_DIMENSIONS"; do
  if [[ "$value" == *REPLACE* ]]; then
    echo "ERROR: configure the CloudWatch metric settings before running." >&2
    exit 1
  fi
done

# Use UTC-aligned windows so consecutive runs compare consistent periods.
END=$(( $(date -u +%s) / 7200 * 7200 ))
CURRENT_START=$((END - 7200))
PREVIOUS_START=$((END - 14400))

timestamp() {
  date -u -d "@$1" '+%Y-%m-%dT%H:%M:%SZ'
}

get_sum() {
  local namespace="$1" metric="$2" start="$3" end="$4"
  shift 4

  aws cloudwatch get-metric-statistics \
    --namespace "$namespace" \
    --metric-name "$metric" \
    --dimensions "$@" \
    --start-time "$(timestamp "$start")" \
    --end-time "$(timestamp "$end")" \
    --period 7200 \
    --statistics Sum \
    --query 'Datapoints[0].Sum' \
    --output text
}

check_source() {
  local source="$1" namespace="$2" metric="$3"
  shift 3
  local dimensions=("$@")
  local current previous result

  current="$(get_sum "$namespace" "$metric" "$CURRENT_START" "$END" "${dimensions[@]}")"
  previous="$(get_sum "$namespace" "$metric" "$PREVIOUS_START" "$CURRENT_START" "${dimensions[@]}")"

  for value in "$current" "$previous"; do
    if [[ ! "$value" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
      echo "ERROR: no valid CloudWatch datapoint for $source (got '$value'). Check metric, dimensions, and permissions." >&2
      return 1
    fi
  done

  result="$(awk -v c="$current" -v p="$previous" \
    -v factor="$SPIKE_FACTOR" -v minimum="$MIN_INCREASE" \
    'BEGIN { if ((c - p) >= minimum && c > p * factor) print "SPIKE"; else print "OK" }')"

  printf '%s: %s | previous 2h=%s, latest 2h=%s\n' \
    "$result" "$source" "$previous" "$current"
}

echo "Checking windows $(timestamp "$PREVIOUS_START") to $(timestamp "$END")"
check_source "Cloud" "$CLOUD_NAMESPACE" "$CLOUD_METRIC" "${CLOUD_DIMENSIONS[@]}"
check_source "Kubernetes" "$K8S_NAMESPACE" "$K8S_METRIC" "${K8S_DIMENSIONS[@]}"
