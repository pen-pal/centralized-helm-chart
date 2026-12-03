#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: bash tests/upgrade_smoke.sh ISOLATED_KUBECONFIG CHART_0_0_1_DIRECTORY" >&2
  exit 2
fi
kubeconfig=$1
baseline=$2
workspace=$(mktemp -d)
trap 'rm -f "$workspace/legacy.yaml" "$workspace/upgrade.yaml"; rmdir "$workspace"' EXIT
chart=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
namespace=${CHART_TEST_NAMESPACE:-chart-upgrade-test}
release=upgrade-smoke

k() { kubectl --kubeconfig "$kubeconfig" --namespace "$namespace" "$@"; }
h() { helm --kubeconfig "$kubeconfig" --namespace "$namespace" "$@"; }
uid() { k get "$1" "$2" -o jsonpath='{.metadata.uid}'; }

k create namespace "$namespace"
k apply -f - <<'YAML'
apiVersion: external-secrets.io/v1
kind: SecretStore
metadata:
  name: upgrade-smoke
spec:
  provider:
    fake:
      data:
        - key: legacy-app
          value: '{"MARKER":"synthetic-value"}'
YAML
k wait --for=condition=Ready secretstore/upgrade-smoke --timeout=90s

cat > "$workspace/legacy.yaml" <<'YAML'
app:
  fullnameOverride: upgrade-app
replicas: 1
image: {repository: busybox, tag: "1.37", pullPolicy: IfNotPresent}
container:
  command: ["sh", "-ec", 'test "$MARKER" = synthetic-value; exec sleep 600']
serviceMonitor: {enabled: false}
secrets:
  enabled: true
  secretStore: {name: upgrade-smoke, kind: SecretStore}
envFromSecret:
  enabled: true
  secretNames: [legacy-app]
migrationJob:
  enabled: true
  command: ["sh", "-ec", 'test "$MARKER" = synthetic-value']
YAML

h install "$release" "$baseline" -f "$workspace/legacy.yaml" --wait --timeout 150s
legacy_deployment=$(uid deployment upgrade-app)
legacy_service=$(uid service upgrade-app)
legacy_external_secret=$(uid externalsecret upgrade-app)
legacy_secret=$(uid secret upgrade-app)
legacy_selector=$(k get deployment upgrade-app -o jsonpath='{.spec.selector.matchLabels}')

cat > "$workspace/upgrade.yaml" <<'YAML'
migrationJob:
  hooks: pre-install,pre-upgrade
  spec: {backoffLimit: 0}
  containerSpec: {volumeMounts: []}
  podSpec: {volumes: []}
container:
  command: ["sh", "-ec", 'test "$MARKER" = synthetic-value; echo smoke-data >/cache/smoke; exec sleep 600']
containerSpec:
  volumeMounts:
    - {name: cache, mountPath: /cache}
podSpec:
  volumes:
    - name: cache
      persistentVolumeClaim: {claimName: upgrade-cache}
persistentVolumeClaims:
  enabled: true
  items:
    - name: upgrade-cache
      retain: true
      spec:
        accessModes: [ReadWriteOnce]
        resources:
          requests: {storage: 100Mi}
YAML

upgrade() {
  h upgrade "$release" "$chart" --reset-then-reuse-values     -f "$workspace/upgrade.yaml" --wait --timeout 150s "$@"
}

# 0.0.1 creates the ExternalSecret as a hook. Adopt only that known object
# if Helm reports that it lacks the regular release ownership annotations.
if output=$(upgrade --dry-run=server 2>&1); then
  echo "The legacy ExternalSecret has compatible Helm ownership metadata."
else
  if [[ "$output" != *"invalid ownership metadata"* || "$output" != *"ExternalSecret"* ]]; then
    printf '%s\n' "$output" >&2
    exit 1
  fi
  echo "Detected the legacy ExternalSecret ownership conflict."
  k annotate externalsecret upgrade-app --overwrite     "meta.helm.sh/release-name=$release" "meta.helm.sh/release-namespace=$namespace"     helm.sh/hook- helm.sh/hook-weight-
fi

# A failing pre-upgrade migration must prevent the workload from receiving
# the new template. A subsequent success must execute and clear the hook.
if output=$(upgrade --set-string 'migrationJob.command=exit 17' 2>&1); then
  echo "Expected the failing pre-upgrade hook to block the upgrade" >&2
  exit 1
fi
if [[ "$output" != *"pre-upgrade"* ]]; then
  printf '%s\n' "$output" >&2
  exit 1
fi
k wait --for=condition=Failed job/upgrade-app-migration --timeout=30s
[[ $(k get deployment upgrade-app -o jsonpath='{.metadata.labels.app\.kubernetes\.io/version}') == 0.0.1 ]]
upgrade
k rollout status deployment/upgrade-app --timeout=100s

[[ $(uid deployment upgrade-app) == "$legacy_deployment" ]]
[[ $(uid service upgrade-app) == "$legacy_service" ]]
[[ $(k get deployment upgrade-app -o jsonpath='{.spec.selector.matchLabels}') == "$legacy_selector" ]]
[[ $(uid externalsecret upgrade-app) == "$legacy_external_secret" ]]
[[ $(uid secret upgrade-app) == "$legacy_secret" ]]
[[ $(k get externalsecrets.v1.external-secrets.io upgrade-app -o jsonpath='{.apiVersion}') == external-secrets.io/v1 ]]
[[ -z $(k get job upgrade-app-migration --ignore-not-found -o name) ]]
k exec deployment/upgrade-app -- grep -Fx smoke-data /cache/smoke

retained_claim=$(uid pvc upgrade-cache)
h uninstall "$release" --wait --timeout 120s
[[ $(uid pvc upgrade-cache) == "$retained_claim" ]]
[[ -z $(k get externalsecret upgrade-app --ignore-not-found -o name) ]]
echo "Upgrade preserved workload identity, selector and synced Secret, enforced the migration hook, and retained the PVC."
