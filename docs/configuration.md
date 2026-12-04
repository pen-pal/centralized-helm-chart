# Configuration guide

## Start with an example

Each file is a standalone set of overrides for [`values.yaml`](../values.yaml). Pick the example closest to your workload, then copy the relevant sections from other examples. Helm merges maps and replaces lists when layering values files. Adjust resource names, image settings, existing Secret and storage references, and any controller-specific values for your cluster.

| Example | What it shows |
| --- | --- |
| [Quick-start Deployment](../examples/quickstart.values.yaml) | One nginx replica, an internal Service and an HTTP readiness probe |
| [HTTP Deployment](../examples/sample.values.yaml) | Named ports, rollout strategy, resource requests and limits, probes, HPA and PDB |
| [Hardened Deployment](../examples/hardened.values.yaml) | Pod Security `restricted` profile: non-root user, seccomp, dropped capabilities and a read-only root filesystem with a writable `/tmp` |
| [StatefulSet and Indexed Job](../examples/stateful-batch.values.yaml) | Headless Service, per-replica claims, PVC retention and Secret injection |
| [DaemonSet](../examples/daemonset.values.yaml) | Node placement, rolling updates and node name from the Downward API |
| [Scheduled and standalone Jobs](../examples/cron-sample.values.yaml) | CronJob time zone and history, one-off Job, and Helm migration hook |
| [Application resources](../examples/app-resources.values.yaml) | ConfigMap via environment and a mounted env file, standalone PVC and namespace-scoped RBAC |
| [Environment and Secret sources](../examples/secret-sources.values.yaml) | ExternalSecret, literal and Secret environment values, a mounted Secret directory, file mount shortcut and init-generated environment file |
| [Gateway API and NetworkPolicy](../examples/networking.values.yaml) | Gateway, HTTPRoute targeting the chart Service, and an ingress policy |
| [Traditional Ingress](../examples/ingress.values.yaml) | HTTP host and path with TLS from an existing Secret |
| [Istio routing](../examples/istio.values.yaml) | Istio Gateway and VirtualService with optional cert-manager Certificate |
| [Prometheus monitoring](../examples/monitoring.values.yaml) | Named Service port and ServiceMonitor for a sample metrics endpoint |

Render an example before installing it.

```sh
helm template demo . --namespace demo -f examples/sample.values.yaml
```

## Choose a workload

| Workload | Values | Native fields |
| --- | --- | --- |
| Deployment | `kind.deployment: true` (default) | `deployment.spec` for rollout strategy, revision history and progress deadline |
| StatefulSet | Disable Deployment and enable `kind.statefulset` | `statefulset.spec` for update strategy, claim templates, retention policy and ordinals |
| DaemonSet | Disable Deployment and enable `kind.daemonset` | `daemonset.spec` for rollout strategy and readiness |
| CronJob | `cronjob.enabled: true` or `kind.cronjob: true` | `cronjob.jobs[].spec` for schedule, time zone, suspend, concurrency and history. Use `jobSpec` on each entry for Job options. |
| Job | Add entries to `jobs` | `jobs[].spec` for Indexed completion, retries per index, failure policy, suspension, deadlines and TTL |
| Migration Job | `migrationJob.enabled: true` | `migrationJob.spec` and `migrationJob.hooks`. The default hook runs on pre-install. |

Select at most one of Deployment, StatefulSet and DaemonSet. Jobs and CronJobs can run alongside that controller. For batch-only releases, disable the default Deployment and Service. A StatefulSet gets a headless Service unless you supply an existing governing Service via `statefulset.spec.serviceName`. Set `replicas` for Deployments and StatefulSets. When HPA is enabled, it owns replica counts.

Resources are named after the release. Set `app.nameOverride` to name them `<release>-<nameOverride>`, or `app.fullnameOverride` to set the exact name. Explicit Job and CronJob names must be unique within their namespace and kind. CronJob names can be at most 52 characters. A standalone Job's Pod template is generally immutable after creation. Use a new Job name when changing its image or command or when a release should run it again.

## Configure Pods and supporting resources

- `podSpec` accepts native Pod fields such as volumes, init containers, topology spread, priority class, runtime class, token projection, Pod-level resources and DRA claims. `podSpec.containers` appends sidecars. For native sidecars, use `podSpec.initContainers` with a per-container restart policy.
- `containerSpec` configures the main container with native fields such as env, volume mounts, resource claims, resize policy, lifecycle hooks and probes. Native fields take precedence over legacy defaults. Secret and environment shortcuts append to the corresponding lists, so give each entry a unique name or mount path.
- Controller sections and Job entries can override shared Pod settings. CronJobs apply top-level values, then `cronjob.defaults`, then the individual entry. Maps merge and lists are replaced. The chart manages workload selectors and Pod templates. Use the shared Pod values to configure templates.
- `scaling` supports Deployment and StatefulSet HPA targets, custom metrics and scaling behavior. Resource utilization targets require corresponding resource requests. `podDisruptionBudget` requires one of `minAvailable` or `maxUnavailable`.
- `service.ports` accepts a native port list and `service.spec` accepts extra fields such as traffic policy and IP family policy. ServiceMonitor is opt-in and requires its CRD and a matching named Service port.
- `extraResources` accepts complete Kubernetes objects for related resources such as DRA claims and platform-managed resources. Install any required CRDs and controllers first.

The [StatefulSet and Job example](../examples/stateful-batch.values.yaml) exercises the StatefulSet rolling update `maxUnavailable` field, enabled by default again in 1.37, along with per-replica PVCs and an Indexed Job. The StatefulSet mounts its generated PVC at `/var/cache/nginx`.

## Create application resources

- `configMaps.enabled` renders named `items` with `data`, `binaryData`, and optional `immutable`. Reference the resulting names from `configMapKeyRef`, `envFrom`, or Pod volumes.
- `persistentVolumeClaims.enabled` renders named standalone claims from `items[].spec`. Set `retain: true` to ask Helm to keep a claim when the release removes it. Backing-volume lifecycle also depends on the storage provisioner and reclaim policy. Use StatefulSet claim templates for storage allocated separately to each replica.
- `rbac.enabled` renders namespaced Roles and RoleBindings. Supply explicit rules for each Role. A Binding can reference a Role via `roleName` or use a native `roleRef`. It defaults to the release ServiceAccount when one is configured, and accepts explicit `subjects`.

Each list entry can set `enabled: false`. The [application resources example](../examples/app-resources.values.yaml) mounts a ConfigMap and PVC and creates a scoped Role and RoleBinding.

## Configure Gateway API and NetworkPolicy

- Enable `gatewayAPI.enabled` and add named entries to `gateways` and `httpRoutes`. Routes can use `gatewayName` and `servicePort` to attach to a same-namespace Gateway and forward to the chart Service. Use native `spec.parentRefs` and `spec.rules` for shared Gateways, cross-namespace references, filters, and custom backends. Install the Gateway API CRDs and a controller that manages the configured GatewayClass. [HTTPRoute documentation](https://gateway-api.sigs.k8s.io/reference/api-types/httproute/)
- Enable `networkPolicy.enabled` and add named entries to `policies`. Each policy requires an explicit `spec.policyTypes` list. The default selector matches the release's Deployment, StatefulSet, or DaemonSet Pods. Set `spec.podSelector` to select other Pods. An explicitly empty selector applies to the entire release namespace. Enforcement requires a compatible CNI. [NetworkPolicy documentation](https://kubernetes.io/docs/concepts/services-networking/network-policies/)

Set `enabled: false` on an individual entry to skip it. See the [networking example](../examples/networking.values.yaml) for a Gateway, route and ingress policy. Adjust its GatewayClass and source namespace to match your cluster.

## Use Secrets as environment variables or files

- **Individual keys** use `containerSpec.env[].valueFrom.secretKeyRef`.
- **ConfigMap values** use `containerSpec.env[].valueFrom.configMapKeyRef` for one key or `containerSpec.envFrom[].configMapRef` for every key. Use a `configMap` volume and a read-only directory mount when the application reads config files. A projected volume can combine ConfigMap, Secret and Downward API files in one directory.
- **All Secret keys** use `containerSpec.envFrom[].secretRef` or enable `envFromSecret` and list Kubernetes Secrets in `secretNames`. With no names, the shortcut uses the chart's full application name.
- **Files** use `podSpec.volumes` with a Secret, projected or CSI source and `containerSpec.volumeMounts` with a read-only directory mount. The `envFromFile` shortcut instead mounts individual keys with `subPath`. Directory-mounted Secret files update eventually. Environment values and `subPath` mounts require a Pod restart to pick up changes.
- **Environment from a generated file** uses `containerSpec.env[].valueFrom.fileKeyRef`. Have an init container write a Kubernetes env file to a shared `emptyDir` volume, and set the reference's `volumeName`, `path` and `key`. The cluster must support the `EnvFiles` feature. Use regular Secret references for credentials. [Kubernetes env files](https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-via-file/)
- **External providers** use `secrets.enabled` with a SecretStore or ClusterSecretStore and `secrets.spec.data` or `dataFrom`. When this integration is enabled, legacy `envFromSecret.secretNames` entries become remote extract keys, and the container references the ExternalSecret target. Use the native container fields for additional existing Kubernetes Secrets. [ExternalSecret API](https://external-secrets.io/latest/api/externalsecret/)

Reference credentials stored in a Kubernetes Secret or external provider. Values and rendered manifests may be retained in Helm release history.

## Upgrade to 1.0.0

1.0.0 changes defaults that decide resource names. Check the plan with `helm template` or the `helm diff` plugin before upgrading. Kubernetes 1.35 or later is required.

- **Resource names.** `app.name`, `app.nameOverride` and `app.fullnameOverride` now default to empty, so resources are named after the release. Releases that relied on the old `test-app` default must set `app.fullnameOverride: test-app`. Otherwise Helm deletes and recreates every resource under the new name, including standalone PVCs that don't set `retain: true`.
- **Ingress, Istio and Certificate names.** The Ingress is named after the full name instead of `app.name`. The Istio VirtualService and Gateway use `<fullname>` and `<fullname>-istio` instead of the release name. The Certificate uses `<fullname>-cert`. A renamed Ingress is recreated, which can provision a new cloud load balancer and address. To keep an Ingress name, set `app.fullnameOverride` to the old `app.name`. If you reference the Istio Gateway from other VirtualServices, update those references.
- **Replicas.** `replicas` defaults to `1` instead of `0`. Set `replicas: 0` explicitly to keep a workload scaled down.
- **Metadata.** The `meta.helm.sh/*` and misspelled `meta.helm.shv1.0.0/release-name` labels and annotations were removed, and `helm.sh/chart` is now `centralized-helm-<version>`. Selectors are unchanged, but Pod template labels changed, so workloads roll once. `namespaceOverride` was removed.

## Upgrade from 0.0.1

Use `helm upgrade RELEASE CHART --namespace NAMESPACE --reset-then-reuse-values` to load the new chart defaults while preserving values provided by the existing release. Add your usual environment-specific overrides as needed.

- ExternalSecret defaults to `external-secrets.io/v1` and is now reconciled as a regular release resource. Set `secrets.apiVersion` for an older operator that serves only `v1beta1`. The old pre-install hook can leave an ExternalSecret without Helm release ownership. Before upgrading, verify that the existing ExternalSecret belongs to this release and adopt that specific object using the commands below. For a pre-install migration, provision its dependencies, including any Secrets, ServiceAccount or PVCs used by the hook, before installation or choose a post-install hook. Set `secrets.hooks: pre-install` if you need the old hook order. The hook order alone does not guarantee the operator has synced the target Secret. Migration Pods inherit shared settings. Override `migrationJob.podSpec.volumes` and `migrationJob.containerSpec.volumeMounts` if a pre-upgrade hook must skip PVCs that the upgrade itself creates.
- Explicit values under `securityContext` now apply. Legacy `securityContext.readOnlyRootFilesystem` is rendered at container level. Verify the image supports those settings, especially `runAsNonRoot`.
- Move shared CronJob Pod overrides to `cronjob.defaults`. Remove disabled per-job env or mount placeholders if those jobs should inherit enabled shared settings. CronJob and Job Pods are excluded from the chart-generated Service selector.
- Set `serviceMonitor.enabled: true` to retain monitoring if your release relied on the former implicit default. When `serviceAccount.enabled: false`, the chart no longer creates a ServiceAccount. Set `serviceAccount.name` to reference an existing one.

For an ExternalSecret created by the previous chart's hook, run the following in the release namespace after verifying its name and ownership. Updating the metadata in place preserves the ExternalSecret and its synced Secret.

```sh
kubectl -n NAMESPACE annotate externalsecret APP_NAME --overwrite \
  meta.helm.sh/release-name=RELEASE \
  meta.helm.sh/release-namespace=NAMESPACE \
  helm.sh/hook- helm.sh/hook-weight-
```

## Render and verify

```sh
helm lint --strict --kube-version 1.37.3 .
helm template demo . --kube-version 1.37.3 -f examples/cron-sample.values.yaml
helm template demo . --kube-version 1.37.3 -f examples/stateful-batch.values.yaml
```

For a target cluster, render with its Kubernetes version and validate with `kubectl apply --dry-run=server -f` against the intended context and namespace. This checks cluster policies and installed resource types.

Run the automated rendering matrix with `ruby tests/render_matrix.rb`. It checks all on/off combinations of six environment and file source groups across controller types, all combinations of the three batch workload switches, bundled examples, and common invalid settings. Add `--schemas` to validate the native resources with kubeconform and Kubernetes schemas for 1.35, 1.36, and 1.37. Controller-specific CRDs require validation on a cluster that serves them.

The [GitHub Actions workflow](../.github/workflows/chart-validation.yaml) runs chart lint and the schema matrix. [`values.schema.json`](../values.schema.json) checks chart-owned values such as toggles, list shapes, and workload selection keys. Native Kubernetes specs stay open and are checked against Kubernetes schemas after rendering.

For a live upgrade test, run `bash tests/upgrade_smoke.sh ISOLATED_KUBECONFIG CHART_0_0_1_DIRECTORY` against a disposable cluster with a default StorageClass and External Secrets Operator serving both `v1beta1` and `v1`. The test installs its own release and fixtures and checks ownership, hook order, and retained storage.
