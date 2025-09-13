#!/usr/bin/env bash

set -euo pipefail

JENKINS_DIR="k8s-manifests"
JENKINS_NAMESPACE="jenkins"
K8S_FILES=(
  "pv.yaml"
  "sa.yaml"
  "deploy.yaml"
  "svc-internal.yaml"
  "svc-nodeport.yaml"
)

print_header() {
  local title="$1"
  printf "\n\033[1;34m==> %s\033[0m\n" "$title"
}

create_namespace() {
  if kubectl get namespace "$JENKINS_NAMESPACE" >/dev/null 2>&1; then
    printf "\033[1;33m[INFO]\033[0m Namespace '%s' already exists\n" "$JENKINS_NAMESPACE"
    return 0
  fi

  if ! kubectl create namespace "$JENKINS_NAMESPACE" >/dev/null 2>&1; then
    printf "\033[1;31m[ERROR]\033[0m Failed to create namespace '%s'\n" "$JENKINS_NAMESPACE" >&2
    return 1
  fi

  printf "\033[1;32m[SUCCESS]\033[0m Namespace created: %s\n" "$JENKINS_NAMESPACE"
}

apply_manifest() {
  local file="$1"
  local filepath="$JENKINS_DIR/$file"

  if [[ ! -f "$filepath" ]]; then
    printf "\033[1;31m[ERROR]\033[0m File not found: %s\n" "$filepath" >&2
    return 1
  fi

  if ! output=$(kubectl apply -n "$JENKINS_NAMESPACE" -f "$filepath" 2>&1); then
    printf "\033[1;31m[FAILED]\033[0m %s\n%s\n" "$file" "$output" >&2
    return 1
  fi

  printf "\033[1;32m[SUCCESS]\033[0m Applied: %s\n" "$file"
}

apply_all_manifests() {
  local success_count=0
  local failure_count=0

  for file in "${K8S_FILES[@]}"; do
    print_header "Applying $file"
    if apply_manifest "$file"; then
      ((success_count++))
    else
      ((failure_count++))
    fi
  done

  printf "\n\033[1;33mSummary:\033[0m\n"
  printf "  ✅ Successful: %d\n" "$success_count"
  printf "  ❌ Failed:     %d\n" "$failure_count"

  if (( failure_count > 0 )); then
    return 1
  fi
}

main() {
  if [[ ! -d "$JENKINS_DIR" ]]; then
    printf "\033[1;31m[ERROR]\033[0m Jenkins directory not found: %s\n" "$JENKINS_DIR" >&2
    return 1
  fi

  print_header "Creating namespace '$JENKINS_NAMESPACE'"
  if ! create_namespace; then
    return 1
  fi

  apply_all_manifests
}

main "$@"