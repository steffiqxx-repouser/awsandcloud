#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command not found: $1"
}

APP_DIR="${APP_DIR:-$PWD}"
CFN_TEMPLATE_FILE="${CFN_TEMPLATE_FILE:-}"
SONAR_HOST_URL="${SONAR_HOST_URL:-}"
SONAR_TOKEN="${SONAR_TOKEN:-}"
SONAR_PROJECT_KEY="${SONAR_PROJECT_KEY:-}"
PREVIOUS_BUILD_WORKFLOW="${PREVIOUS_BUILD_WORKFLOW:-${GITHUB_WORKFLOW:-}}"
PREVIOUS_BUILD_BRANCH="${PREVIOUS_BUILD_BRANCH:-${GITHUB_REF_NAME:-}}"

[[ -d "$APP_DIR" ]] || fail "Application directory does not exist: $APP_DIR"
APP_DIR="$(cd "$APP_DIR" && pwd)"
[[ -n "$CFN_TEMPLATE_FILE" ]] || fail "Set CFN_TEMPLATE_FILE to the CloudFormation template path."
[[ -n "$SONAR_HOST_URL" && -n "$SONAR_TOKEN" && -n "$SONAR_PROJECT_KEY" ]] ||
  fail "Set SONAR_HOST_URL, SONAR_TOKEN, and SONAR_PROJECT_KEY."
[[ -n "${GITHUB_REPOSITORY:-}" && -n "${GITHUB_RUN_ID:-}" ]] ||
  fail "Run in GitHub Actions or set GITHUB_REPOSITORY and GITHUB_RUN_ID."
[[ "$GITHUB_RUN_ID" =~ ^[0-9]+$ ]] || fail "GITHUB_RUN_ID must be numeric."
[[ -n "$PREVIOUS_BUILD_WORKFLOW" && -n "$PREVIOUS_BUILD_BRANCH" ]] ||
  fail "Set GITHUB_WORKFLOW and GITHUB_REF_NAME, or their PREVIOUS_BUILD_* overrides."

require_command python3
require_command curl
require_command gh
require_command aws
require_command realpath

cd "$APP_DIR"
[[ -f "$CFN_TEMPLATE_FILE" ]] || fail "CloudFormation template not found: $CFN_TEMPLATE_FILE"
CFN_TEMPLATE_FILE="$(realpath "$CFN_TEMPLATE_FILE")"

if [[ -x ./mvnw ]]; then
  BUILD_TOOL=(./mvnw)
  BUILD_KIND=maven
elif [[ -f pom.xml ]]; then
  require_command mvn
  BUILD_TOOL=(mvn)
  BUILD_KIND=maven
elif [[ -x ./gradlew ]]; then
  BUILD_TOOL=(./gradlew)
  BUILD_KIND=gradle
elif [[ -f build.gradle || -f build.gradle.kts ]]; then
  require_command gradle
  BUILD_TOOL=(gradle)
  BUILD_KIND=gradle
else
  fail "No Maven (pom.xml) or Gradle build found in $APP_DIR."
fi

printf 'Running Java test and build checks (%s)...\n' "$BUILD_KIND"
if [[ "$BUILD_KIND" == maven ]]; then
  "${BUILD_TOOL[@]}" --batch-mode clean verify
else
  "${BUILD_TOOL[@]}" --no-daemon clean build
fi

printf 'Confirming test cases were executed...\n'
python3 - "$APP_DIR" <<'PY'
import pathlib
import sys
import xml.etree.ElementTree as ET

root = pathlib.Path(sys.argv[1])
patterns = (
    "target/surefire-reports/TEST-*.xml",
    "target/failsafe-reports/TEST-*.xml",
    "build/test-results/test/TEST-*.xml",
)
reports = sorted({path for pattern in patterns for path in root.glob(pattern)})
if not reports:
    sys.exit("ERROR: No Maven Surefire/Failsafe or Gradle test reports found.")

count = 0
for report in reports:
    try:
        suite = ET.parse(report).getroot()
    except ET.ParseError as exc:
        sys.exit(f"ERROR: Cannot parse test report {report}: {exc}")
    count += int(suite.attrib.get("tests", len(suite.findall(".//testcase"))))

if count == 0:
    sys.exit("ERROR: The build succeeded but no test cases were executed.")
print(f"Executed test cases: {count}")
PY

printf 'Checking SonarQube quality gate...\n'
sonar_url="${SONAR_HOST_URL%/}/api/qualitygates/project_status"
sonar_response="$(curl --fail --silent --show-error \
  --user "${SONAR_TOKEN}:" \
  --get --data-urlencode "projectKey=${SONAR_PROJECT_KEY}" \
  "$sonar_url")" || fail "Unable to retrieve SonarQube quality gate status."
SONAR_RESPONSE="$sonar_response" python3 - <<'PY'
import json
import os
import sys

try:
    status = json.loads(os.environ["SONAR_RESPONSE"])["projectStatus"]
except (KeyError, json.JSONDecodeError) as exc:
    sys.exit(f"ERROR: Invalid SonarQube quality gate response: {exc}")

gate = status.get("status", "UNKNOWN")
if gate != "OK":
    failed = [
        f"{condition.get('metricKey', 'condition')}={condition.get('actualValue', 'n/a')}"
        for condition in status.get("conditions", [])
        if condition.get("status") != "OK"
    ]
    detail = f" ({', '.join(failed)})" if failed else ""
    sys.exit(f"ERROR: SonarQube quality gate is {gate}{detail}.")
print("SonarQube quality gate: OK")
PY

printf 'Checking for a previous successful GitHub Actions build...\n'
previous_run_id="$(gh run list \
  --repo "$GITHUB_REPOSITORY" \
  --workflow "$PREVIOUS_BUILD_WORKFLOW" \
  --branch "$PREVIOUS_BUILD_BRANCH" \
  --status success \
  --limit 100 \
  --json databaseId \
  --jq "[.[] | select(.databaseId != ${GITHUB_RUN_ID})][0].databaseId // empty")" ||
  fail "Unable to query successful GitHub Actions runs."
[[ -n "$previous_run_id" ]] ||
  fail "No prior successful run found for workflow '$PREVIOUS_BUILD_WORKFLOW' on '$PREVIOUS_BUILD_BRANCH'."
printf 'Previous successful workflow run: %s\n' "$previous_run_id"

printf 'Validating CloudFormation template...\n'
template_path="$(realpath "$CFN_TEMPLATE_FILE")"
template_body="file://${template_path}"
aws cloudformation validate-template --template-body "$template_body" >/dev/null ||
  fail "CloudFormation template validation failed."
aws cloudformation get-template-summary --template-body "$template_body" >/dev/null ||
  fail "CloudFormation template summary validation failed."

printf 'Predeployment checks passed. No deployment was performed.\n'
