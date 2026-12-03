# Kubernetes App Helm Chart

Deploy a Kubernetes application with one reusable Helm chart. Choose a Deployment, StatefulSet, or DaemonSet, then enable the Jobs, networking, storage, and access controls your application needs. Configure native Kubernetes fields through values and use the same chart across environments.

- [Helm repository](https://pen-pal.github.io/kubernetes-app-helm-chart/)
- [Configuration guide](docs/configuration.md)
- [Default values](values.yaml)

## Quick start

Install the published chart with Helm. This example starts one nginx replica and creates a ClusterIP Service.

```sh
helm repo add kubernetes-app https://pen-pal.github.io/kubernetes-app-helm-chart/
helm repo update kubernetes-app

helm upgrade --install demo kubernetes-app/app \
  --version 0.1.0 \
  --namespace demo --create-namespace \
  --set app.fullnameOverride=demo \
  --set replicas=1 \
  --set image.repository=nginx \
  --set-string image.tag=1.28 \
  --set containerPort.http=80 \
  --wait

kubectl -n demo port-forward svc/demo 8080:80
```

Open [localhost:8080](http://localhost:8080) while the port forward is running. Without overrides, the chart's Deployment starts at zero replicas and its default resource name is `test-app`. Set an application-specific `app.fullnameOverride` when installing multiple releases into the same namespace.

## Pick an example

Each file is a standalone values override. Download or copy the closest example and pass it with `-f`. Read its prerequisites before enabling integrations.

| I want to… | Values example |
| --- | --- |
| Deploy a web service with probes, HPA and a disruption budget | [HTTP Deployment](examples/sample.values.yaml) |
| Run a stateful service with per-replica storage | [StatefulSet and Indexed Job](examples/stateful-batch.values.yaml) |
| Run an agent on each eligible node | [DaemonSet](examples/daemonset.values.yaml) |
| Schedule a task or run a one-time Job or migration | [Batch workloads](examples/cron-sample.values.yaml) |
| Load Secret and ConfigMap values into environment variables and files | [Secret sources](examples/secret-sources.values.yaml) · [ConfigMap, PVC and RBAC](examples/app-resources.values.yaml) |
| Route HTTP traffic and restrict Pod access | [Gateway API and NetworkPolicy](examples/networking.values.yaml) |
| Use an Ingress controller or Istio | [Ingress](examples/ingress.values.yaml) · [Istio](examples/istio.values.yaml) |
| Scrape application metrics | [Prometheus ServiceMonitor](examples/monitoring.values.yaml) |

```sh
helm template demo kubernetes-app/app --version 0.1.0 \
  --namespace demo -f my-values.yaml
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

[License](LICENSE)
