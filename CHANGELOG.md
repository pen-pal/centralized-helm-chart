# Changelog

All notable changes to this chart. Versions match `chart-v<version>` tags.

## 1.0.0

Breaking release. Read [Upgrade to 1.0.0](docs/configuration.md#upgrade-to-100) before upgrading.

### Breaking
- `app.name`, `app.nameOverride` and `app.fullnameOverride` default to empty, so resources are named after the release instead of `test-app`.
- The Ingress, Istio VirtualService, Istio Gateway and Certificate are named from the full name (`<fullname>`, `<fullname>-istio`, `<fullname>-cert`), like every other resource.
- `replicas` defaults to `1`.
- Requires Kubernetes 1.35 or later (`kubeVersion: >=1.35.0-0`).

### Changed
- Resource labels follow Kubernetes recommended labels: `helm.sh/chart` is now `centralized-helm-<version>`, and the misspelled `meta.helm.shv1.0.0/release-name` and `meta.helm.sh/release-namespace` labels and annotations were removed. Helm adds its own ownership annotations. Selector labels are unchanged, but Pod template labels changed, so workloads roll once on upgrade.
- Istio Gateway and VirtualService carry the common labels. The Gateway `environment` label now uses `environment` (previously always `dev`).
- `NOTES.txt` now lists the created workload, Service, Jobs and Ingress hosts, and warns when `replicas` is 0.

### Removed
- `namespaceOverride`. It only changed the removed metadata. Use `helm --namespace`.
- Unused template helpers.

## 0.2.0

- Chart renamed from `app` to `centralized-helm`. See the README for moving releases.
- Signed releases published on GitHub Pages.
