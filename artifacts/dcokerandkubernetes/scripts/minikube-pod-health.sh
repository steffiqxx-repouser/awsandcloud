#!/usr/bin/env bash
set -euo pipefail

MINIKUBE_CONTEXT="${MINIKUBE_CONTEXT:-minikube}"

if ! command -v kubectl >/dev/null 2>&1; then
  echo "Error: kubectl is required. Install kubectl and add it to PATH." >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 is required. Install Python 3 and add it to PATH." >&2
  exit 1
fi

python3 - "$MINIKUBE_CONTEXT" <<'PY'
import json
import subprocess
import sys

context = sys.argv[1]
get_pods = subprocess.run(
    ["kubectl", f"--context={context}", "get", "pods", "--all-namespaces", "--output=json"],
    capture_output=True,
    text=True,
    check=False,
)
if get_pods.returncode != 0:
    print(
        f"Error: could not read Pods from Kubernetes context '{context}'. "
        "Check that Minikube is running and the context is available.",
        file=sys.stderr,
    )
    if get_pods.stderr:
        print(get_pods.stderr, file=sys.stderr, end="")
    sys.exit(1)

try:
    pods = json.loads(get_pods.stdout).get("items", [])
except json.JSONDecodeError as error:
    print(f"Error: kubectl returned invalid Pod data: {error}", file=sys.stderr)
    sys.exit(1)

failing = 0
running = 0
unknown = 0
ready_pods = []
failure_reasons = {
    "CrashLoopBackOff",
    "CreateContainerConfigError",
    "CreateContainerError",
    "CreatePodSandboxError",
    "ErrImagePull",
    "ImagePullBackOff",
    "InvalidImageName",
    "RunContainerError",
}

for pod in pods:
    status = pod.get("status", {})
    phase = status.get("phase", "Unknown")
    container_statuses = status.get("containerStatuses", [])
    all_statuses = container_statuses + status.get("initContainerStatuses", [])
    has_failed_container = any(
        container.get("state", {}).get("terminated", {}).get("exitCode", 0) != 0
        or container.get("state", {}).get("waiting", {}).get("reason") in failure_reasons
        for container in all_statuses
    )

    if phase == "Failed" or has_failed_container:
        failing += 1
        continue

    ready_condition = any(
        condition.get("type") == "Ready" and condition.get("status") == "True"
        for condition in status.get("conditions", [])
    )
    all_containers_ready = bool(container_statuses) and all(
        container.get("ready", False) for container in container_statuses
    )

    if phase == "Running" and ready_condition and all_containers_ready:
        running += 1
        metadata = pod.get("metadata", {})
        ready_pods.append((metadata.get("namespace", "default"), metadata.get("name")))
    else:
        unknown += 1

total = failing + running + unknown
print(f"Minikube context: {context}")
print(f"Total pods: {total}")
print(f"Successfully running (ready): {running}")
print(f"Failing: {failing}")
print(f"Unknown / not ready: {unknown}")

log_errors = 0
for namespace, name in ready_pods:
    print(f"\n--- Logs: {namespace}/{name} (last 75 lines per container) ---")
    result = subprocess.run(
        [
            "kubectl",
            f"--context={context}",
            "logs",
            "--namespace",
            namespace,
            name,
            "--all-containers=true",
            "--tail=75",
        ],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.stdout:
        print(result.stdout, end="" if result.stdout.endswith("\n") else "\n")
    else:
        print("(no log entries returned)")
    if result.returncode != 0:
        log_errors += 1
        print(f"Error: could not fetch logs for {namespace}/{name}.", file=sys.stderr)
        if result.stderr:
            print(result.stderr, file=sys.stderr, end="")

if log_errors:
    print(f"Error: log retrieval failed for {log_errors} ready Pod(s).", file=sys.stderr)
    sys.exit(1)
PY
