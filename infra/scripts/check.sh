#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INFRA_DIR="${REPO_ROOT}/infra"
TFLINT_CONFIG="${INFRA_DIR}/.tflint.hcl"

TARGETS=(
  "bootstrap"
  "modules/platform"
  "envs/staging"
  "envs/prod"
)

echo "==> [1/4] Checking Terraform formatting..."
terraform -chdir="${INFRA_DIR}" fmt -check -recursive

echo "==> [2/4] Initializing TFLint plugins..."
tflint --init --config="${TFLINT_CONFIG}"

for target in "${TARGETS[@]}"; do
  target_dir="${INFRA_DIR}/${target}"
  echo "==> [3/4] Validating & linting infra/${target}..."
  terraform -chdir="${target_dir}" init -backend=false -input=false >/dev/null
  terraform -chdir="${target_dir}" validate
  tflint --chdir="${target_dir}" --config="${TFLINT_CONFIG}"
done

for target in "${TARGETS[@]}"; do
  target_dir="${INFRA_DIR}/${target}"
  echo "==> [4/4] Running Terraform tests in infra/${target}..."
  terraform -chdir="${target_dir}" test
done

echo "All Terraform format, lint, validation, and test checks passed."
