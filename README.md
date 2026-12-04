# Centralized Helm

Deploy a Kubernetes application with one reusable Helm chart. Choose a Deployment, StatefulSet, or DaemonSet, then enable the Jobs, networking, storage, and access controls your application needs. Configure native Kubernetes fields through values and use the same chart across environments.

- [Helm repository](https://penpalabs.github.io/centralized-helm/)
- [Configuration guide](docs/configuration.md)
- [Default values](values.yaml)

## Quick start

Use Helm to render the chart locally. To install, you also need `kubectl` and access to a Kubernetes cluster. The [quick-start values](examples/quickstart.values.yaml) deploy one nginx replica, expose an internal HTTP Service, and check that nginx is ready to accept requests.

From a checkout of this repository:

```sh
helm template demo . --namespace demo -f examples/quickstart.values.yaml

helm upgrade --install demo . \
  --namespace demo --create-namespace \
  -f examples/quickstart.values.yaml --wait

kubectl -n demo port-forward svc/demo 8080:80
```

Open [localhost:8080](http://localhost:8080) while the port forward is running. Stop it with Ctrl+C and remove the release with `helm uninstall demo --namespace demo`.

### Install from GitHub Pages

Install the published chart as `centralized/centralized-helm`. Download the quick-start values directly from GitHub Pages to run this example without a checkout.

```sh
helm repo add centralized https://penpalabs.github.io/centralized-helm/
helm repo update centralized
helm search repo centralized/centralized-helm --versions
curl -fLO https://penpalabs.github.io/centralized-helm/examples/quickstart.values.yaml

helm upgrade --install demo centralized/centralized-helm \
  --version 0.2.0 --namespace demo --create-namespace \
  -f quickstart.values.yaml --wait
```

### Verify the chart signature

With Helm 4.3 or later, download the [release signing key](https://penpalabs.github.io/centralized-helm/helm-signing-key.asc) and check that its fingerprint matches `1D04D75FFEDE6880798C8FEA9B9A306872EBF9B4` before using it.

```sh
curl -fLO https://penpalabs.github.io/centralized-helm/helm-signing-key.asc
gpg --show-keys --fingerprint helm-signing-key.asc
helm pull centralized/centralized-helm --version 0.2.0 \
  --verify --keyring ./helm-signing-key.asc
```

## Configure a release

Keep one small values file per application or environment. Helm merges maps and replaces lists when you pass multiple `-f` files. See the [configuration guide](docs/configuration.md) for the workload-specific override order.

| Value | What it controls |
| --- | --- |
| `app.fullnameOverride` | Kubernetes resource names. Set a distinct name for each release in the same namespace, or use an empty string to let the chart derive the name. |
| `kind` | Enables the primary controller. Deployment is enabled by default. Disable it when selecting StatefulSet or DaemonSet. |
| `replicas` | Desired Pod count for Deployments and StatefulSets. Defaults to zero. An enabled HPA manages the count. |
| `image.repository`, `image.tag` | Container image and version. Quote numeric-looking tags such as `"1.28"`. |
| `containerPort`, `service` | Named container ports and the Kubernetes Service that exposes them. Use `service.ports` for explicit Service ports and targets. |
| `podSpec`, `containerSpec` | Native Pod and primary container settings such as volumes, resource requests, probes, and Secret references. |
| `cronjob.jobs`, `jobs`, `migrationJob` | Schedules, standalone Jobs, and migration hooks. Disable the Deployment and Service for a batch-only release. |

## Pick an example

Each file is a standalone values override. Download or copy the closest example and pass it with `-f`. Read its prerequisites before enabling integrations.

| I want to… | Values example |
| --- | --- |
| Start a minimal web service | [Quick-start Deployment](examples/quickstart.values.yaml) |
| Deploy a web service with probes, HPA and a disruption budget | [HTTP Deployment](examples/sample.values.yaml) |
| Run a stateful service with per-replica storage | [StatefulSet and Indexed Job](examples/stateful-batch.values.yaml) |
| Run an agent on each eligible node | [DaemonSet](examples/daemonset.values.yaml) |
| Schedule a task or run a one-time Job or migration | [Batch workloads](examples/cron-sample.values.yaml) |
| Load Secret and ConfigMap values into environment variables and files | [Secret sources](examples/secret-sources.values.yaml) · [ConfigMap, PVC and RBAC](examples/app-resources.values.yaml) |
| Route HTTP traffic and restrict Pod access | [Gateway API and NetworkPolicy](examples/networking.values.yaml) |
| Use an Ingress controller or Istio | [Ingress](examples/ingress.values.yaml) · [Istio](examples/istio.values.yaml) |
| Scrape application metrics | [Prometheus ServiceMonitor](examples/monitoring.values.yaml) |

```sh
helm template demo . --namespace demo -f examples/sample.values.yaml
```

## What the chart manages

| Area | Options |
| --- | --- |
| Workloads | Deployment, StatefulSet, DaemonSet, CronJob, standalone Jobs, Helm migration hooks |
| Configuration | Literal env vars, Secret and ConfigMap refs, projected and CSI volumes, External Secrets Operator, init-generated env files |
| Traffic | Services, Ingress, Gateway API, Istio, NetworkPolicy, optional cert-manager Certificate |
| Operations | HPA, PodDisruptionBudget, probes, ServiceMonitor, Stakater Reloader annotations |
| Application resources | ConfigMaps, PVCs, ServiceAccounts, Roles and RoleBindings |

Choose at most one of Deployment, StatefulSet, and DaemonSet. Batch workloads can run alongside it. Use `podSpec` and `containerSpec` for native Pod and primary container fields. Optional integrations require the corresponding cluster controllers or CRDs. The [configuration guide](docs/configuration.md) covers precedence, storage, Secret injection, and networking.

## Compatibility and upgrades

The render and schema matrix covers Kubernetes **1.35, 1.36, and 1.37**. A Kubernetes 1.37 kind cluster was used for workload smoke tests and the Helm upgrade from `0.0.1` to `0.1.0`. Validate Gateway and NetworkPolicy behavior with the controller and CNI you deploy.

Upgrading from `0.0.1`? Read the [upgrade notes](docs/configuration.md#upgrade-from-001) before upgrading, especially if the chart previously created an ExternalSecret as a Helm hook.

## Development and releases

```sh
helm lint --strict .
ruby tests/render_matrix.rb --schemas
```

Publish a chart version by pushing a `chart-v<VERSION>` tag that matches `Chart.yaml`. The [Pages workflow](.github/workflows/publish-pages.yaml) builds the Helm repository from those versioned tags so older releases remain available. See the [release guide](docs/releasing.md).

## License

[MIT](LICENSE)
