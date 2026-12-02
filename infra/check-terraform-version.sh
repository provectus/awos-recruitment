#!/usr/bin/env bash
# Fail if the local Terraform is not the version in infra/.terraform-version.
# required_version in versions.tf is a range (#159), so Terraform itself does
# not check the exact version. tfenv and tenv read .terraform-version from the
# current directory and its parents, so this script runs terraform from infra/.
set -euo pipefail

cd "$(dirname "$0")"
want=$(tr -d '[:space:]' < .terraform-version)

if ! command -v terraform >/dev/null 2>&1; then
  echo "terraform not found. Install Terraform $want, for example with tfenv or tenv." >&2
  exit 1
fi

have=$(terraform version -json | sed -n 's/.*"terraform_version": *"\([^"]*\)".*/\1/p')
if [ "$have" != "$want" ]; then
  echo "Terraform $have is installed, but infra/.terraform-version is $want." >&2
  echo "Install Terraform $want, for example with tfenv or tenv." >&2
  exit 1
fi
