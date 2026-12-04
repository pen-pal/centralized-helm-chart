<p align="center">
  <img src="https://raw.githubusercontent.com/penpalabs/centralized-helm/main/site/icon.svg" width="112" alt="Centralized Helm logo">
</p>

<h1 align="center">Centralized Helm</h1>

<p align="center">
  <strong>One reusable Helm chart for running your own applications on Kubernetes.</strong>
</p>

<p align="center">
  <a href="https://github.com/penpalabs/centralized-helm/actions/workflows/chart-validation.yaml"><img src="https://github.com/penpalabs/centralized-helm/actions/workflows/chart-validation.yaml/badge.svg" alt="Chart validation"></a>
  <a href="https://github.com/penpalabs/centralized-helm/actions/workflows/security.yaml"><img src="https://github.com/penpalabs/centralized-helm/actions/workflows/security.yaml/badge.svg" alt="Security"></a>
  <a href="https://penpalabs.github.io/centralized-helm/"><img src="https://img.shields.io/badge/dynamic/yaml?url=https%3A%2F%2Fpenpalabs.github.io%2Fcentralized-helm%2Findex.yaml&amp;query=%24.entries%5B%27centralized-helm%27%5D%5B0%5D.version&amp;label=chart&amp;logo=helm&amp;color=0F1689" alt="Latest chart version"></a>
  <img src="https://img.shields.io/badge/kubernetes-1.35%2B-326CE5?logo=kubernetes&amp;logoColor=white" alt="Kubernetes 1.35+">
  <img src="https://img.shields.io/badge/helm-4-0F1689?logo=helm&amp;logoColor=white" alt="Helm 4">
  <a href="https://www.conventionalcommits.org/"><img src="https://img.shields.io/badge/conventional%20commits-1.0.0-FE5196?logo=conventionalcommits&amp;logoColor=white" alt="Conventional Commits"></a>
  <a href="https://github.com/penpalabs/centralized-helm/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#-install">🚀 Install</a> ·
  <a href="#-how-values-work">🔧 Values</a> ·
  <a href="#-examples">📚 Examples</a> ·
  <a href="#-parameters">📋 Parameters</a> ·
  <a href="#-upgrading">🆙 Upgrading</a> ·
  <a href="https://penpalabs.github.io/centralized-helm/">🌐 Helm repository</a>
</p>

---

Most teams copy the same Deployment, Service, Ingress and HPA templates into every repository. This chart puts them in one place instead. Each application keeps only a small values file that describes its image, ports and the features it needs. You turn on features such as an Ingress, an autoscaler or a CronJob in that file. You don't write any templates.

- 🎯 **One chart, many apps.** Install it once per application, with a different values file each time.
- 🧱 **Native Kubernetes fields.** `podSpec`, `containerSpec` and the `*.spec` blocks accept plain Kubernetes YAML, so you aren't limited to the fields the chart wraps.
- 🧪 **Tested.** CI lints every example and renders hundreds of value combinations against Kubernetes 1.35, 1.36 and 1.37 schemas.
- 🔐 **Signed and scanned.** Published to a Helm repository with GPG provenance files and to GHCR as an OCI artifact with a cosign signature. Every change is scanned for secrets and misconfigurations.

## 🧩 What the chart creates

Pick at most one long-running workload. Batch workloads can run next to it or on their own.

| | Area | Resources |
| --- | --- | --- |
| 🏗️ | Workloads | Deployment, StatefulSet or DaemonSet, plus CronJobs, Jobs and a Helm-hook migration Job |
| 🌐 | Networking | Service, headless Service, Ingress, Gateway API Gateway and HTTPRoute, Istio Gateway and VirtualService, NetworkPolicy |
| 🔑 | Configuration | ConfigMaps, ExternalSecret (External Secrets Operator), env vars, Secret and ConfigMap mounts |
| 📈 | Operations | HorizontalPodAutoscaler, PodDisruptionBudget, ServiceMonitor (Prometheus Operator), Stakater Reloader annotation |
| 🛡️ | Access and storage | ServiceAccount (with optional AWS IRSA role), Roles, RoleBindings, PersistentVolumeClaims |
| ➕ | Anything else | `extraResources` takes complete Kubernetes objects |

Integrations that rely on CRDs, such as ExternalSecret, ServiceMonitor, Gateway API, Istio and cert-manager, are off by default. Enable one only after its operator and CRDs are installed in the cluster.

## ✅ Prerequisites

- Kubernetes 1.35 or later. CI tests 1.35, 1.36 and 1.37.
- Helm 4. CI uses Helm 4.3.2, which you also need for `--verify`. Helm 3 is not tested.

## 🚀 Install

### 📦 From the Helm repository

```sh
helm repo add centralized https://penpalabs.github.io/centralized-helm/
helm repo update centralized

# See the published versions
helm search repo centralized/centralized-helm --versions

# Install with a values file
helm upgrade --install my-app centralized/centralized-helm \
  --namespace my-app --create-namespace \
  -f my-app.values.yaml
```

Add `--version X.Y.Z` to pin a chart version. Pin the version in production so an unrelated chart release can't change your app.

### 🐳 From GitHub Container Registry (OCI)

Releases after 1.0.0 are also published as OCI artifacts. No `helm repo add` is needed:

```sh
helm upgrade --install my-app oci://ghcr.io/penpalabs/charts/centralized-helm \
  --version X.Y.Z --namespace my-app --create-namespace -f my-app.values.yaml
```

### ⚡ Try it in 30 seconds

The [quick-start values](https://github.com/penpalabs/centralized-helm/blob/main/examples/quickstart.values.yaml) deploy one nginx replica behind an internal Service:

```sh
curl -fLO https://penpalabs.github.io/centralized-helm/examples/quickstart.values.yaml
helm upgrade --install demo centralized/centralized-helm \
  --namespace demo --create-namespace -f quickstart.values.yaml --wait
kubectl -n demo port-forward svc/demo 8080:80   # open http://localhost:8080
```

### 💻 From source

```sh
git clone https://github.com/penpalabs/centralized-helm.git
cd centralized-helm
helm upgrade --install demo . --namespace demo --create-namespace -f examples/quickstart.values.yaml
```

### 🧹 Uninstall

```sh
helm uninstall my-app --namespace my-app
```

Helm leaves PersistentVolumeClaims marked `retain: true` in place, as well as claims created by StatefulSet `volumeClaimTemplates`. Delete them yourself if you no longer need the data.

### 🔏 Verify the chart signature

Download the [release signing key](https://penpalabs.github.io/centralized-helm/helm-signing-key.asc). Check that its fingerprint is `C9FA B340 5D47 7EFE 0412  82AD E9BC 178C C69C 17E6`, then verify the chart:

```sh
curl -fLO https://penpalabs.github.io/centralized-helm/helm-signing-key.asc
gpg --show-keys --fingerprint helm-signing-key.asc
helm pull centralized/centralized-helm --verify --keyring ./helm-signing-key.asc
```

> [!NOTE]
> The signing key was rotated on 2026-12-04, and every published version was re-signed with the new key. If you saved the previous key (`1D04 D75F … 72EB F9B4`), download the key again.

For the OCI chart, verify its keyless [cosign](https://docs.sigstore.dev/cosign/) signature:

```sh
cosign verify ghcr.io/penpalabs/charts/centralized-helm:X.Y.Z \
  --certificate-identity-regexp 'https://github.com/penpalabs/centralized-helm/.github/workflows/.*' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

## 🔧 How values work

The chart's defaults live in [`values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/values.yaml). Don't edit that file. Write your own file that holds only the settings you change, and pass it to Helm.

### 📝 A minimal values file for your app

```yaml
# my-app.values.yaml
app:
  fullnameOverride: my-app        # Optional. Resources are named after the release by default.

replicas: 2
image:
  repository: ghcr.io/acme/my-app
  tag: "1.4.2"                    # Quote tags so YAML keeps them as strings.
  pullPolicy: IfNotPresent

containerPort:
  http: 8080                      # Named container ports. The Service mirrors them.

containerSpec:                    # Any native container field
  readinessProbe:
    httpGet: {path: /healthz, port: http}
  resources:
    requests: {cpu: 100m, memory: 128Mi}
    limits: {memory: 256Mi}
  env:
    - name: LOG_LEVEL
      value: info
```

```sh
helm upgrade --install my-app centralized/centralized-helm -n my-app -f my-app.values.yaml
```

### 🔀 Ways to pass values

| Method | Example | Use it for |
| --- | --- | --- |
| `-f` / `--values` | `-f base.yaml -f prod.yaml` | Everything you keep in Git. You can pass it more than once. |
| `--set` | `--set replicas=3` | One-off overrides, such as in CI. |
| `--set-string` | `--set-string image.tag=1.30` | Values that must stay strings, such as image tags that look like numbers. |
| `--set-json` | `--set-json 'podSpec.tolerations=[{"operator":"Exists"}]'` | Lists and objects on the command line. |
| `--set-file` | `--set-file configMaps.items[0].data.app\.conf=./app.conf` | Loading a value from a local file. |

**Precedence (lowest to highest):** chart `values.yaml`, then each `-f` file in the order given, then `--set*` flags. Later sources win.

**Merging:** Helm merges maps key by key, but a list from a later source **replaces** the whole list from an earlier one. To change one entry of `cronjob.jobs`, `jobs` or `containerSpec.env`, repeat the full list in the later file. To remove a default map key, set it to `null`.

**Validation:** [`values.schema.json`](https://github.com/penpalabs/centralized-helm/blob/main/values.schema.json) checks the chart's own keys, such as types, toggles and list shapes. Helm rejects an invalid file before rendering. Native Kubernetes blocks are not checked by the schema. Kubernetes validates them when you apply.

### 🗂️ Layering files across environments

The usual pattern for a team that runs many apps from this chart:

```text
deploy/
├── base.values.yaml          # Organization defaults: security context, pull secrets, labels
└── api/
    ├── values.yaml           # Settings for the app: image, ports, probes
    ├── values.staging.yaml   # Staging changes only: replicas, hostnames
    └── values.prod.yaml      # Production changes only: HPA, PDB, resources
```

```sh
helm upgrade --install api centralized/centralized-helm --version X.Y.Z \
  -n api -f deploy/base.values.yaml -f deploy/api/values.yaml -f deploy/api/values.prod.yaml
```

### 🧬 How workloads inherit settings

Top-level Pod settings apply to every workload the chart renders: the main controller, Jobs, CronJobs and the migration Job. Settings like these:

`image`, `container`, `containerPort`, `podSpec`, `containerSpec`, `securityContext`, `resource`, `nodeSelector`, `extraEnv` and the rest

To change a setting for one workload only, repeat the key inside that workload's section. The same merge rules apply: maps merge, lists replace.

| Workload | Effective settings |
| --- | --- |
| Deployment, StatefulSet or DaemonSet | top-level → `deployment.*` / `statefulset.*` / `daemonset.*` |
| Job | top-level → `jobs[i].*` |
| CronJob | top-level → `cronjob.defaults` → `cronjob.jobs[i].*` |
| Migration Job | top-level → `migrationJob.*` |

```yaml
image: {repository: ghcr.io/acme/api, tag: "2.0.0"}
cronjob:
  enabled: true
  jobs:
    - name: api-nightly-report
      schedule: "0 2 * * *"
      container: {command: ["./api", "report"]}  # Same image, different command
      resource:
        value: {requests: {cpu: 50m}}            # Overrides only for this CronJob
```

Each controller's `spec` field (`deployment.spec`, `jobs[i].spec` and so on) is the native Kubernetes spec. The chart always sets `selector` and `template` itself. Use `podSpec` and `containerSpec` to change the Pod.

### 🔍 Inspect what you deployed

```sh
helm show values centralized/centralized-helm      # Chart defaults
helm template my-app centralized/centralized-helm -f my-app.values.yaml   # Render without installing
helm get values my-app -n my-app                   # Values you supplied for a live release
helm get manifest my-app -n my-app                 # What Helm applied
```

## 📚 Examples

Each file in [`examples/`](https://github.com/penpalabs/centralized-helm/tree/main/examples) is a complete, standalone values file that CI tests. Copy the closest one and edit it. The examples are also published at `https://penpalabs.github.io/centralized-helm/examples/<file>` and included in the chart package (`helm pull --untar`).

| I want to… | Example |
| --- | --- |
| Start with a minimal web service | [`quickstart.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/quickstart.values.yaml) |
| Run a production-style web service with probes, HPA and a PDB | [`sample.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/sample.values.yaml) |
| Meet the Pod Security `restricted` profile (non-root, read-only root filesystem) | [`hardened.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/hardened.values.yaml) |
| Run a StatefulSet with per-replica storage, plus an Indexed Job | [`stateful-batch.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/stateful-batch.values.yaml) |
| Run one Pod on every node | [`daemonset.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/daemonset.values.yaml) |
| Run CronJobs, one-off Jobs and a migration hook | [`cron-sample.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/cron-sample.values.yaml) |
| Load Secrets as env vars or files (with External Secrets) | [`secret-sources.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/secret-sources.values.yaml) |
| Create ConfigMaps, PVCs and RBAC | [`app-resources.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/app-resources.values.yaml) |
| Route traffic with Gateway API and restrict it with NetworkPolicy | [`networking.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/networking.values.yaml) |
| Use an Ingress controller | [`ingress.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/ingress.values.yaml) |
| Use Istio | [`istio.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/istio.values.yaml) |
| Have Prometheus scrape the app | [`monitoring.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/monitoring.values.yaml) |

The [configuration guide](https://github.com/penpalabs/centralized-helm/blob/main/docs/configuration.md) covers each topic in more depth.

## 📋 Parameters

Defaults are shown as they appear in `values.yaml`. Lists that accept entries also take `enabled: false` on a single entry to skip it.

> [!IMPORTANT]
> Always set `image.repository` and `image.tag`. When they're empty, the chart falls back to `nginx:latest`.
> The chart sets no security context by default. Start from [`hardened.values.yaml`](https://github.com/penpalabs/centralized-helm/blob/main/examples/hardened.values.yaml) to run as non-root with a read-only root filesystem.

### Application and workload selection

| Key | Description | Default |
| --- | --- | --- |
| `app.name` | Short app name for the `app.kubernetes.io/name` annotation | `""` (uses `nameOverride`, then the release name) |
| `app.nameOverride` | Suffix for resource names: `<release>-<nameOverride>` | `""` |
| `app.fullnameOverride` | Exact name of every chart resource | `""` (uses the release name) |
| `app.defaultLabels` | Extra labels added to every resource and Pod | `{}` |
| `environment` | Environment name, used in Istio labels and the fallback Ingress host | `production` |
| `kind.deployment` / `kind.statefulset` / `kind.daemonset` | Main controller. Enable at most one | `true` / `false` / `false` |
| `kind.cronjob` | Same as `cronjob.enabled` | `false` |
| `replicas` | Replica count for a Deployment or StatefulSet. Ignored when `scaling.enabled` | `1` |
| `deployment.spec` | Native DeploymentSpec fields, such as `strategy` and `revisionHistoryLimit` | `{}` |
| `statefulset.spec` | Native StatefulSetSpec fields, such as `volumeClaimTemplates` and `serviceName` | `{}` |
| `statefulset.publishNotReadyAddresses` | Set on the generated headless Service | `true` |
| `daemonset.spec` | Native DaemonSetSpec fields, such as `updateStrategy` | `{}` |
| `update.minReadySeconds` | Older setting for Deployment `minReadySeconds`. `deployment.spec` takes precedence | `10` |

`deployment`, `statefulset` and `daemonset` also accept any of the Pod keys below. A key set there overrides the top-level value for that controller only.

### Pod and container

| Key | Description | Default |
| --- | --- | --- |
| `image.repository` | Image repository | `""` (uses `nginx`) |
| `image.tag` | Image tag. Quote numeric-looking tags | `""` (uses `latest`) |
| `image.digest` | `sha256:…` digest. Used in place of the tag | unset |
| `image.pullPolicy` | `Always`, `IfNotPresent` or `Never` | `Always` |
| `image.pullSecrets` | One Secret name or a list of names | `""` |
| `container.command` | A string, run with `/bin/sh -c`, or an exec list | `""` |
| `container.args` | Container args | `[]` |
| `containerPort` | Map of port name to number. Also the default Service ports | `{http: 1337}` |
| `podSpec` | Native PodSpec fields: `volumes`, `initContainers`, `topologySpreadConstraints` and more. `podSpec.containers` adds sidecars | `{}` |
| `containerSpec` | Native fields for the main container: `env`, `envFrom`, `volumeMounts`, `resources`, probes, `lifecycle` and more. These win over chart defaults | `{}` |
| `podAnnotations` | Pod annotations. Values are rendered with `tpl` | `{}` |
| `podLabels` | Extra Pod labels | `{}` |
| `nodeSelector` / `affinity` / `tolerations` | Pod scheduling | `{}` / `{}` / `[]` |
| `securityContext` | PodSecurityContext. `readOnlyRootFilesystem` here moves to the container | `{}` |
| `containerSecurityContext` | Container SecurityContext | `{}` |
| `resource.value` | Container resources. `containerSpec.resources` overrides it | `{}` |
| `kubeProbe.enabled` | Turns on the probes in `kubeProbe.liveness` / `readiness` / `startupProbe`. Setting probes in `containerSpec` is preferred | `false` |

### ServiceAccount

| Key | Description | Default |
| --- | --- | --- |
| `serviceAccount.enabled` | Create a ServiceAccount and use it for the Pods | `true` |
| `serviceAccount.name` | Account name. With `enabled: false`, the name of an existing account to use | `""` (uses the full name) |
| `serviceAccount.annotations` | ServiceAccount annotations | `{}` |
| `serviceAccount.roleArn` | AWS IRSA role, added as `eks.amazonaws.com/role-arn` | `""` |

### Environment variables and secrets

| Key | Description | Default |
| --- | --- | --- |
| `extraEnv.enabled` / `extraEnv.values` | Map of literal env vars, added after `containerSpec.env` | `false` / `{}` |
| `envFromSecret.enabled` | Import every key of the named Secrets as env vars | `false` |
| `envFromSecret.secretNames` | Existing Secret names, or provider keys to extract when `secrets.enabled` | `[]` (uses the full name) |
| `envFromSecret.decodingStrategy` | ExternalSecret extract decoding | `None` |
| `envFromFile.enabled` / `envFromFile.secrets` | Mount single Secret keys as read-only files (`name`, `secretName`, `secretKey`, `mountPath`) | `false` / `[]` |
| `secrets.enabled` | Render an ExternalSecret. Requires External Secrets Operator | `false` |
| `secrets.apiVersion` | ExternalSecret API version | `external-secrets.io/v1` |
| `secrets.secretStore` | `name`, `kind` and `refreshInterval` of the store | `{}` |
| `secrets.spec` | Native ExternalSecret spec: `target`, `data`, `dataFrom` | `{}` |
| `secrets.hooks` | Render as a Helm hook, such as `pre-install`. Read the upgrade notes first | `""` |

### Application resources

| Key | Description | Default |
| --- | --- | --- |
| `configMaps.enabled` / `configMaps.items` | ConfigMaps (`name`, `data`, `binaryData`, `immutable`, `annotations`) | `false` / `[]` |
| `persistentVolumeClaims.enabled` / `persistentVolumeClaims.items` | Standalone PVCs (`name`, `spec`, `annotations`, `retain`) | `false` / `[]` |
| `rbac.enabled` | Render namespaced Roles and RoleBindings | `false` |
| `rbac.roles` | `name` and `rules` | `[]` |
| `rbac.roleBindings` | `name` plus `roleName` or `roleRef`. `subjects` defaults to the app ServiceAccount | `[]` |
| `extraResources` | List of complete Kubernetes objects, rendered as-is | `[]` |

### Service and networking

| Key | Description | Default |
| --- | --- | --- |
| `service.enabled` | Create a Service for the main controller | `true` |
| `service.type` | Service type | `ClusterIP` |
| `service.protocol` | Protocol for generated ports | `TCP` |
| `service.ports` | Native port list. When empty, it mirrors `containerPort` | `[]` |
| `service.spec` | Extra native ServiceSpec fields | `{}` |
| `ingress.enabled` | Parent switch for Ingress and Istio | `false` |
| `ingress.annotations` | Shared Ingress annotations | unset |
| `ingress.standard.enabled` | Render a `networking.k8s.io/v1` Ingress | `false` |
| `ingress.standard.className` | IngressClass | `alb` |
| `ingress.standard.annotations` | Ingress annotations, merged over `ingress.annotations` | `{}` |
| `ingress.standard.hosts` | `host` and `paths[]` (`path`, `pathType`, `port` given as a name or number) | sample hosts |
| `ingress.standard.tls` | `enabled`, `secretName`, `hosts` | disabled |
| `ingress.istio.enabled` | Render Istio resources | `false` |
| `ingress.istio.selector` | Istio ingress gateway label value | `ingress` |
| `ingress.istio.endpoints` | Hostnames | sample hosts |
| `ingress.istio.gateway.enabled` / `.ports` | Istio Gateway and its servers | `false` |
| `ingress.istio.virtualService.enabled` / `.gateway` / `.config.http` | VirtualService routes | `false` |
| `ingress.istio.tls.*` | TLS credential and an optional cert-manager `certificate` | disabled |
| `gatewayAPI.enabled` | Render Gateway API resources | `false` |
| `gatewayAPI.gateways` | `name`, `annotations`, native `spec` | `[]` |
| `gatewayAPI.httpRoutes` | `name`, plus `gatewayName` and `servicePort` or native `spec.parentRefs` and `spec.rules` | `[]` |
| `networkPolicy.enabled` / `networkPolicy.policies` | `name` and native `spec`. `podSelector` defaults to this app's Pods | `false` / `[]` |

### Scaling, availability and monitoring

| Key | Description | Default |
| --- | --- | --- |
| `scaling.enabled` | Create an HPA for a Deployment or StatefulSet | `false` |
| `scaling.replicas.min` / `.max` | HPA bounds | `1` / `5` |
| `scaling.metrics` | Native HPA metrics | `[]` |
| `scaling.type.resource` | CPU and memory utilization targets, used when `metrics` is empty | `{memory: 50, cpu: 50}` |
| `scaling.behavior` | Native HPA behavior | `{}` |
| `podDisruptionBudget.enabled` | Create a PDB. Set exactly one of `minAvailable` and `maxUnavailable` | `false` |
| `podDisruptionBudget.unhealthyPodEvictionPolicy` | Native field | unset |
| `serviceMonitor.enabled` | Create a ServiceMonitor. Requires Prometheus Operator | `false` |
| `serviceMonitor.namespace` / `.port` / `.path` / `.interval` | Scrape settings | `kube-prometheus-stack` / `metrics` / `/metrics` / `10s` |
| `configReloader.enabled` | Add the Stakater Reloader `auto` annotation | `true` |

### Batch workloads

| Key | Description | Default |
| --- | --- | --- |
| `jobs` | Standalone Jobs: `name`, native `spec`, plus any Pod key | `[]` |
| `cronjob.enabled` | Render `cronjob.jobs` | `false` |
| `cronjob.defaults` | Pod keys shared by all CronJobs | `{}` |
| `cronjob.jobs` | `name` (52 characters at most), `schedule`, native `spec` and `jobSpec`, plus any Pod key | one sample entry |
| `cronjob.persistence.enabled` / `.claimName` | Mount an existing PVC into CronJobs. Each entry lists its mounts in `volumeMount.volumes` | `false` / `uploads` |
| `migrationJob.enabled` | Helm-hook Job, such as for database migrations | `false` |
| `migrationJob.hooks` | Hook events | `pre-install` |
| `migrationJob.command` | Container command for the migration | `""` |
| `migrationJob.spec` | Native JobSpec | `{}` (`backoffLimit: 1`) |

## 🆙 Upgrading

Read the [CHANGELOG](https://github.com/penpalabs/centralized-helm/blob/main/CHANGELOG.md) before you upgrade. Version-specific steps are in the [configuration guide](https://github.com/penpalabs/centralized-helm/blob/main/docs/configuration.md#upgrade-from-001).

```sh
helm upgrade my-app centralized/centralized-helm --version X.Y.Z -n my-app -f my-app.values.yaml
```

Pass your values files again on every upgrade. `--reuse-values` keeps the old chart defaults, so new defaults never take effect. If you rely on stored values, use `--reset-then-reuse-values` instead.

**Upgrading to 1.0.0** changes default names and the replica count. See [Upgrade to 1.0.0](https://github.com/penpalabs/centralized-helm/blob/main/docs/configuration.md#upgrade-to-100) before you upgrade a 0.x release.

The `chart-v0.1.0` release was published as `centralized/app`. To move a release to `centralized/centralized-helm`, upgrade with the same release name, namespace and values.

## 🛠️ Development

```sh
helm lint --strict .
helm template demo . -f examples/sample.values.yaml
ruby tests/render_matrix.rb --schemas    # Needs helm, ruby and kubeconform
```

- `tests/render_matrix.rb` renders every example and hundreds of value combinations, and checks the chart's rejection rules. With `--schemas`, it also validates the output against the Kubernetes 1.35, 1.36 and 1.37 schemas.
- `tests/upgrade_smoke.sh` runs a live upgrade test against a disposable cluster.
- When you change a template, add or update an example and the matching parameter row above.

### 🔒 Git hooks and security checks

```sh
brew install pre-commit gitleaks actionlint helm
pre-commit install            # commit, commit-msg and pre-push hooks
pre-commit run --all-files
```

The hooks run gitleaks and TruffleHog for secrets, zizmor and actionlint for workflows, shellcheck, `helm lint` and file hygiene checks. The `security` workflow runs the same scanners in CI, plus Trivy on the chart rendered with `examples/hardened.values.yaml`. Workflow actions are pinned to commit SHAs and images to digests. Run `scripts/pin-ci.sh` after you change a workflow.

### 🏷️ Commits and releases

Use [Conventional Commits](https://www.conventionalcommits.org/) for PR titles and commit messages, because they decide the next version:

| Prefix | Release |
| --- | --- |
| `fix:` | Patch, such as 1.0.1 |
| `feat:` | Minor, such as 1.1.0 |
| `feat!:` or a `BREAKING CHANGE:` footer | Major, such as 2.0.0 |
| `docs:`, `ci:`, `chore:`, `test:` | No release |

Release Please keeps a release pull request open on `main` with the next version and CHANGELOG entry. Merging it tags `chart-vX.Y.Z` and publishes the chart to GitHub Pages and GHCR. See the [release guide](https://github.com/penpalabs/centralized-helm/blob/main/docs/releasing.md).

## 📄 License

[MIT](https://github.com/penpalabs/centralized-helm/blob/main/LICENSE)
