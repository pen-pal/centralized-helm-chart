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
  helm package "$scratch/$tag" --destination "$output"
done <<< "$tags"

helm repo index "$output" --url "$repository_url"
sed "s|__REPOSITORY_URL__|$repository_url|g" site/index.html > "$output/index.html"
cp values.yaml "$output/values.yaml"
cp -R examples "$output/examples"
