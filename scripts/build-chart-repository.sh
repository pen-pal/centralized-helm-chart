#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 OUTPUT_DIRECTORY REPOSITORY_URL" >&2
  exit 2
fi

chart_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
output=$1
repository_url=${2%/}
mkdir -p "$output"
output=$(cd "$output" && pwd)
cd "$chart_root"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
signing_args=()
# Signing is optional for local builds. HELM_SIGNING_KEY_NAME is the key's
# user ID ("Name <email>"), which Helm uses to pick the key from the keyring.
if [[ -n "${HELM_SIGNING_KEYRING:-}" ]]; then
  : "${HELM_SIGNING_KEY_NAME:?HELM_SIGNING_KEY_NAME is required with HELM_SIGNING_KEYRING}"
  signing_args=(--sign --key "$HELM_SIGNING_KEY_NAME" --keyring "$HELM_SIGNING_KEYRING")
fi
tags=$(git tag --list 'chart-v*' --sort=version:refname)

if [[ -z "$tags" ]]; then
  echo "No chart-v<VERSION> tags found" >&2
  exit 1
fi

while IFS= read -r tag; do
  version=${tag#chart-v}
  mkdir "$scratch/$tag"
  git archive "$tag" | tar -x -C "$scratch/$tag"
  chart_version=$(helm show chart "$scratch/$tag" | sed -n 's/^version: //p')
  if [[ "$chart_version" != "$version" ]]; then
    echo "$tag: Chart.yaml version is $chart_version" >&2
    exit 1
  fi
  helm lint --strict "$scratch/$tag"
  helm package "$scratch/$tag" --destination "$output" ${signing_args[@]+"${signing_args[@]}"}
done <<< "$tags"

if [[ -n "${HELM_SIGNING_KEYRING:-}" ]]; then
  for archive in "$output"/*.tgz; do
    helm verify "$archive" --keyring "$chart_root/site/helm-signing-key.asc"
  done
fi

helm repo index "$output" --url "$repository_url"
sed "s|__REPOSITORY_URL__|$repository_url|g" site/index.html > "$output/index.html"
cp site/helm-signing-key.asc "$output/helm-signing-key.asc"
cp site/icon.svg "$output/icon.svg"
cp values.yaml "$output/values.yaml"
cp -R examples "$output/examples"
