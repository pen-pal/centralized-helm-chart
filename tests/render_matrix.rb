#!/usr/bin/env ruby
require "open3"
require "tempfile"
require "yaml"

ROOT = File.expand_path("..", __dir__)
VERSIONS = %w[1.35.11 1.36.7 1.37.3].freeze
CONTROLLERS = %w[deployment statefulset daemonset].freeze
BATCH = %w[CronJob Job].freeze
ENVIRONMENT = YAML.load_file(File.join(__dir__, "environment.values.yaml"))
CUSTOM_KINDS = %w[ExternalSecret ServiceMonitor Gateway HTTPRoute VirtualService Certificate].freeze

def assert(condition, message)
  raise message unless condition
end

def render(values, version, error: nil)
  Tempfile.create(["chart-values", ".yaml"]) do |file|
    file.write(YAML.dump(values))
    file.flush
    yaml, stderr, status = Open3.capture3(
      "helm", "template", "matrix", ROOT, "-n", "workloads",
      "--kube-version", version, "-f", file.path
    )
    if error
      assert(!status.success? && stderr.include?(error), "Expected #{error}, got #{stderr}")
      return []
    end
    assert(status.success?, stderr)
    YAML.load_stream(yaml).compact
  end
end

def pods(documents)
  documents.filter_map do |document|
    template = if document["kind"] == "CronJob"
      document.dig("spec", "jobTemplate", "spec", "template")
    else
      document.dig("spec", "template")
    end
    [document, template] if template
  end
end

def check_pod(document, template, values)
  spec = template.fetch("spec")
  container = spec.fetch("containers").first
  expected_env = values.dig("containerSpec", "env").to_a +
    values.dig("extraEnv", "values").to_h.sort.map { |name, value| {"name" => name, "value" => value.to_s} }
  assert(container["env"].to_a == expected_env, "env entries changed")
  expected_refs = values.dig("containerSpec", "envFrom").to_a
  if values.key?("envFromSecret")
    names = values.key?("secrets") ? ["synced-secret"] : ENVIRONMENT.dig("envFromSecret", "secretNames")
    expected_refs += names.map { |name| {"secretRef" => {"name" => name}} }
  end
  assert(container["envFrom"].to_a == expected_refs, "envFrom entries changed")
  expected_volumes = values.dig("podSpec", "volumes").to_a
  expected_mounts = values.dig("containerSpec", "volumeMounts").to_a
  if values.key?("envFromFile")
    [["legacy-file", "existing-secret", "app.ini", "/etc/legacy"],
     ["provider-file", values.key?("secrets") ? "synced-secret" : "matrix", "config.yaml", "/etc/provider"]].each do |name, secret, key, directory|
      expected_volumes += [{"name" => name, "secret" => {"secretName" => secret, "items" => [{"key" => key, "path" => key}]}}]
      expected_mounts += [{"name" => name, "mountPath" => "#{directory}/#{key}", "subPath" => key, "readOnly" => true}]
    end
  end
  assert(spec["volumes"].to_a == expected_volumes, "volume sources changed")
  assert(container["volumeMounts"].to_a == expected_mounts, "file mounts changed")
  if BATCH.include?(document["kind"])
    assert(!template.dig("metadata", "labels").key?("app.kubernetes.io/part-of"), "Batch Pod matches Service selector")
    expected = document["kind"] == "CronJob" ? "OnFailure" : "Never"
    assert(spec["restartPolicy"] == expected, "Wrong batch restart policy")
  else
    selectors = document.dig("spec", "selector", "matchLabels")
    assert(selectors.all? { |name, value| template.dig("metadata", "labels", name) == value }, "Controller selector mismatch")
  end
end

def check_external_secret(documents, values)
  resource = documents.find { |doc| doc["kind"] == "ExternalSecret" }
  assert((!resource.nil?) == values.key?("secrets"), "Unexpected ExternalSecret presence")
  return unless resource

  spec = resource.fetch("spec")
  expected_keys = ["custom"]
  expected_keys << "config.yaml" if values.key?("envFromFile")
  assert(spec.fetch("data").map { |entry| entry["secretKey"] } == expected_keys, "Wrong ESO remote mappings")
  expected_extracts = values.key?("envFromSecret") ? ENVIRONMENT.dig("envFromSecret", "secretNames") : []
  assert(spec["dataFrom"].to_a.map { |entry| entry.dig("extract", "key") } == expected_extracts, "Wrong ESO extracts")
end

def environment_matrix(version, manifests)
  toggles = %w[extraEnv envFromSecret envFromFile native-env native-files secrets]
  [nil, *CONTROLLERS].each do |controller|
    [false, true].repeated_permutation(toggles.size) do |flags|
      features = toggles.zip(flags).to_h
      values = ENVIRONMENT.slice(*features.select { |name, enabled| enabled && ENVIRONMENT.key?(name) }.keys)
      values["containerSpec"] = {}
      values["containerSpec"].merge!(ENVIRONMENT.fetch("containerSpec").slice("env", "envFrom")) if features["native-env"]
      if features["native-files"]
        values["containerSpec"]["volumeMounts"] = ENVIRONMENT.dig("containerSpec", "volumeMounts")
        values["podSpec"] = ENVIRONMENT.fetch("podSpec")
      end
      values.merge!(
        "kind" => CONTROLLERS.to_h { |kind| [kind, controller == kind] },
        "cronjob" => {"enabled" => true, "jobs" => [{"name" => "scheduled", "schedule" => "0 * * * *"}]},
        "jobs" => [{"name" => "oneshot"}],
        "migrationJob" => {"enabled" => true}
      )
      documents = render(values, version)
      workloads = pods(documents)
      assert(workloads.length == (controller ? 4 : 3), "Missing workload")
      workloads.each { |document, pod| check_pod(document, pod, values) }
      check_external_secret(documents, values)
      documents.each { |document| manifests[YAML.dump(document)] = true }
    rescue RuntimeError => error
      raise "#{version}, #{controller || 'batch only'}, #{features.select { |_, enabled| enabled }.keys.join(', ')}: #{error.message}"
    end
  end
end

def workload_matrix(version, manifests)
  [nil, *CONTROLLERS].each do |controller|
    [false, true].repeated_permutation(3) do |cron, job, migration|
      values = {
        "kind" => CONTROLLERS.to_h { |kind| [kind, controller == kind] },
        "cronjob" => {"enabled" => cron},
        "jobs" => job ? [{"name" => "standalone"}] : [],
        "migrationJob" => {"enabled" => migration},
        "service" => {"enabled" => !controller.nil?}
      }
      documents = render(values, version)
      names = pods(documents).map { |doc, _| doc.dig("metadata", "name") }.sort
      expected = []
      expected << "matrix" if controller
      expected << "test" if cron
      expected << "standalone" if job
      expected << "matrix-migration" if migration
      assert(names == expected.sort, "Wrong workloads for #{controller}, cron=#{cron}, job=#{job}, migration=#{migration}")
      documents.each { |doc| manifests[YAML.dump(doc)] = true }
    end
  end
end

def check_integrations(version, manifests)
  values = YAML.safe_load(<<~'YAML')
    app: {name: app, fullnameOverride: matrix-app}
    kind: {deployment: false, statefulset: true, cronjob: true}
    image:
      repository: example.invalid/app
      digest: sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
      pullSecrets: [first, second]
    serviceAccount: {enabled: false, name: existing}
    podAnnotations: {example.net/namespace: '{{ .Release.Namespace }}'}
    podSpec:
      automountServiceAccountToken: false
      initContainers:
        - name: generate-config
          image: busybox:1.37
          command: ["sh", "-c", "echo \"MODE='production'\" > /generated/config.env"]
          volumeMounts: [{name: generated, mountPath: /generated}]
      volumes: [{name: generated, emptyDir: {}}]
    containerSpec:
      env:
        - name: GENERATED_MODE
          valueFrom:
            fileKeyRef: {volumeName: generated, path: config.env, key: MODE}
    service:
      ports: [{name: http, port: 80, targetPort: http}]
      spec: {internalTrafficPolicy: Cluster}
    scaling: {enabled: true}
    podDisruptionBudget: {enabled: true, maxUnavailable: 0}
    statefulset:
      spec:
        serviceName: existing-headless
        persistentVolumeClaimRetentionPolicy: {whenScaled: Retain, whenDeleted: Retain}
    cronjob:
      persistence: {enabled: true, claimName: uploads}
      defaults:
        extraEnv: {enabled: true, values: {CRON_ONLY: yes}}
      jobs:
        - name: indexed-cron
          spec: {schedule: '10 0 * * *', timeZone: Etc/UTC, successfulJobsHistoryLimit: 0, suspend: false}
          container: {command: ["echo", "hello"]}
          podSpec: {restartPolicy: Never}
          volumeMount:
            volumes: [{name: uploads, mountPath: /mnt/uploads}]
          jobSpec: {completionMode: Indexed, completions: 2, parallelism: 1, backoffLimitPerIndex: 0}
        - name: regular-cron
          schedule: '0 * * * *'
          extraEnv: {enabled: false}
    jobs:
      - name: suspended-job
        spec: {suspend: true, backoffLimit: 0, ttlSecondsAfterFinished: 0}
    migrationJob: {enabled: true, hooks: 'pre-install,pre-upgrade', command: 'echo migration'}
    serviceMonitor: {enabled: true, port: http}
    ingress:
      enabled: true
      annotations: {example.net/shared: true}
      standard:
        enabled: true
        annotations: {example.net/local: example}
        tls: {enabled: true, secretName: actual-tls}
      istio:
        enabled: true
        tls: {enabled: true, certificate: {enabled: true, namespace: mesh}}
        gateway: {enabled: true}
        virtualService:
          enabled: true
          config:
            http:
              - route:
                  - destination: {}
                    weight: 100
    extraResources:
      - apiVersion: v1
        kind: ConfigMap
        metadata: {name: external-config}
        data: {mode: production}
  YAML
  documents = render(values, version)
  index = documents.to_h { |doc| [[doc["kind"], doc.dig("metadata", "name")], doc] }
  resources = documents.group_by { |doc| doc["kind"] }
  stateful = resources.fetch("StatefulSet").first
  assert(stateful.dig("spec", "serviceName") == "existing-headless" && !stateful["spec"].key?("replicas"), "Service/HPA conflict")
  assert(!index.key?(["Service", "matrix-app-headless"]), "Extra headless Service")
  assert(resources.fetch("HorizontalPodAutoscaler").first.dig("spec", "scaleTargetRef", "kind") == "StatefulSet", "Wrong HPA target")
  assert(resources.fetch("PodDisruptionBudget").first.dig("spec", "maxUnavailable") == 0, "PDB zero value lost")
  assert(resources.fetch("ServiceMonitor").first.dig("spec", "namespaceSelector", "matchNames") == ["workloads"], "Wrong monitor namespace selector")
  ingress = resources.fetch("Ingress").first
  assert(ingress.dig("spec", "tls", 0, "secretName") == "actual-tls", "Ingress ignored TLS secret")
  assert(ingress.dig("metadata", "annotations", "example.net/shared") == "true" &&
    ingress.dig("metadata", "annotations", "example.net/local") == "example", "Ingress annotations lost")
  route = resources.fetch("VirtualService").first.dig("spec", "http", 0, "route", 0, "destination")
  assert(route == {"host" => "matrix-app.workloads.svc.cluster.local", "port" => {"number" => 80}}, "Wrong Istio destination")
  assert(resources.fetch("Certificate").first.dig("metadata", "namespace") == "mesh", "Wrong certificate namespace")
  %w[Ingress/matrix-app Gateway/matrix-app-istio VirtualService/matrix-app Certificate/matrix-app-cert].each do |ref|
    assert(index.key?(ref.split("/")), "#{ref} does not use the full name")
  end
  assert(resources.fetch("VirtualService").first.dig("spec", "gateways") == ["matrix-app-istio"], "VirtualService gateway mismatch")
  assert(index.key?(["ConfigMap", "external-config"]), "Extra resources missing")
  assert(!resources.key?("ServiceAccount"), "Unexpected ServiceAccount")
  cron = index.fetch(["CronJob", "indexed-cron"]).fetch("spec")
  assert(cron["successfulJobsHistoryLimit"] == 0 && cron["suspend"] == false, "CronJob falsy settings lost")
  cron_pod = cron.dig("jobTemplate", "spec", "template", "spec")
  assert(cron_pod["restartPolicy"] == "Never" && cron_pod["volumes"].any? { |v| v["name"] == "uploads" }, "CronJob Pod overrides lost")
  assert(cron_pod.dig("containers", 0, "env").any? { |env| env["name"] == "CRON_ONLY" }, "Shared CronJob env lost")
  regular = index.fetch(["CronJob", "regular-cron"])
  assert(!regular.dig("spec", "jobTemplate", "spec", "template", "spec", "containers", 0, "env").any? { |env| env["name"] == "CRON_ONLY" }, "CronJob overrides leaked")
  jobs = index.fetch(["Job", "suspended-job"]).fetch("spec")
  assert(jobs.values_at("suspend", "backoffLimit", "ttlSecondsAfterFinished") == [true, 0, 0], "Job falsy settings lost")
  pods(documents).each do |doc, pod|
    spec = pod.fetch("spec")
    expected_account = doc.dig("metadata", "annotations", "helm.sh/hook") ? nil : "existing"
    assert(spec["serviceAccountName"] == expected_account, "Wrong ServiceAccount")
    assert(spec["imagePullSecrets"] == [{"name" => "first"}, {"name" => "second"}], "Image pull secrets lost")
    assert(spec.dig("containers", 0, "image") == "example.invalid/app@#{values.dig('image', 'digest')}", "Image digest lost")
    assert(pod.dig("metadata", "annotations", "example.net/namespace") == "workloads", "Pod annotation not expanded")
    assert(spec.dig("containers", 0, "env", 0, "valueFrom", "fileKeyRef", "key") == "MODE", "Env file reference lost")
  end
  documents.each { |document| manifests[YAML.dump(document)] = true }
end

def check_networking(version, manifests)
  values = YAML.load_file(File.join(ROOT, "examples", "networking.values.yaml"))
  gateway = values.fetch("gatewayAPI")
  policy = values.fetch("networkPolicy")
  gateway["gateways"] << gateway["gateways"].first.merge("name" => "secondary")
  gateway["gateways"] << {"enabled" => false}
  gateway["httpRoutes"] << {
    "name" => "shared",
    "spec" => {"parentRefs" => [{"name" => "shared-gateway", "namespace" => "infra"}], "rules" => []}
  }
  gateway["httpRoutes"] << {"enabled" => false}
  policy["policies"] << {"name" => "namespace-wide", "spec" => {"podSelector" => {}, "policyTypes" => ["Egress"], "egress" => []}}
  policy["policies"] << {"enabled" => false}

  docs = render(values, version)
  resources = docs.group_by { |doc| doc["kind"] }
  assert(resources.fetch("Gateway").size == 2, "Gateway loop or toggle failed")
  routes = resources.fetch("HTTPRoute").to_h { |route| [route.dig("metadata", "name"), route["spec"]] }
  assert(routes.size == 2, "HTTPRoute loop or toggle failed")
  assert(routes.dig("app-http", "parentRefs", 0, "name") == "app-gateway", "HTTPRoute parent reference lost")
  assert(routes.dig("app-http", "rules", 0, "backendRefs", 0) == {"name" => "networked-app", "port" => 80}, "HTTPRoute backend lost")
  assert(routes.dig("shared", "parentRefs", 0, "namespace") == "infra" && routes.dig("shared", "rules") == [], "Explicit HTTPRoute spec changed")
  policies = resources.fetch("NetworkPolicy").to_h { |entry| [entry.dig("metadata", "name"), entry["spec"]] }
  assert(policies.size == 2, "NetworkPolicy loop or toggle failed")
  assert(policies.dig("app-ingress", "podSelector", "matchLabels") == resources.fetch("Service").first.dig("spec", "selector"), "NetworkPolicy selector drifted")
  assert(policies.dig("namespace-wide", "podSelector") == {}, "Explicit namespace-wide policy selector lost")
  docs.each { |doc| manifests[YAML.dump(doc)] = true }

  gateway["enabled"] = policy["enabled"] = false
  docs = render(values, version)
  assert(docs.none? { |doc| %w[Gateway HTTPRoute NetworkPolicy].include?(doc["kind"]) }, "Disabled networking resources rendered")
end

def check_app_resources(version, manifests)
  values = YAML.load_file(File.join(ROOT, "examples", "app-resources.values.yaml"))
  values["configMaps"]["items"].concat([
    {"name" => "second-config", "data" => {"NUMBER" => 42, "FLAG" => false}, "immutable" => false},
    {"enabled" => false}
  ])
  values["persistentVolumeClaims"]["items"].append({"enabled" => false})
  values["rbac"]["roles"].append({"enabled" => false})
  values["rbac"]["roleBindings"].concat([
    {
      "name" => "existing-role",
      "roleRef" => {"apiGroup" => "rbac.authorization.k8s.io", "kind" => "ClusterRole", "name" => "view"},
      "subjects" => [{"kind" => "ServiceAccount", "namespace" => "workloads", "name" => "existing"}]
    },
    {"enabled" => false}
  ])
  documents = render(values, version)
  index = documents.to_h { |doc| [[doc["kind"], doc.dig("metadata", "name")], doc] }
  config = index.fetch(["ConfigMap", "second-config"])
  assert(config["immutable"] == false && config["data"] == {"FLAG" => "false", "NUMBER" => "42"}, "ConfigMap types changed")
  claim = index.fetch(["PersistentVolumeClaim", "worker-cache"])
  assert(claim.dig("metadata", "annotations", "helm.sh/resource-policy") == "keep", "PVC retention annotation lost")
  assert(claim.dig("spec", "resources", "requests", "storage") == "1Gi", "PVC storage request lost")
  role = index.fetch(["Role", "worker-config-reader"])
  assert(role.dig("rules", 0, "resourceNames") == ["worker-config"], "Role scope changed")
  binding = index.fetch(["RoleBinding", "worker-config-reader"])
  assert(binding.dig("subjects", 0) == {"kind" => "ServiceAccount", "namespace" => "workloads", "name" => "example-worker"}, "RoleBinding uses the wrong account")
  explicit = index.fetch(["RoleBinding", "existing-role"])
  assert(explicit.dig("roleRef", "kind") == "ClusterRole" && explicit.dig("subjects", 0, "name") == "existing", "Explicit RoleBinding changed")
  documents.each { |doc| manifests[YAML.dump(doc)] = true }
  %w[configMaps persistentVolumeClaims rbac].each { |key| values[key]["enabled"] = false }
  assert(render(values, version).none? { |doc| %w[ConfigMap PersistentVolumeClaim Role RoleBinding].include?(doc["kind"]) }, "Disabled application resources rendered")
end

def check_invalid_values(version)
  [
    [{"replicas" => -1}, "/replicas"],
    [{"kind" => {"statefulSet" => true}}, "/kind"],
    [{"podSpec" => "invalid"}, "/podSpec"],
    [{"gatewayAPI" => {"httproutes" => []}}, "/gatewayAPI"],
    [{"kind" => {"statefulset" => true}}, "Enable only one"],
    [{"jobs" => [{}]}, "jobs[].name is required"],
    [{"cronjob" => {"enabled" => true, "jobs" => [{"name" => "missing-schedule"}]}}, "schedule or spec.schedule is required"],
    [{"cronjob" => {"enabled" => true, "jobs" => [{"name" => "a" * 53, "schedule" => "0 * * * *"}]}}, "52 characters"],
    [{"jobs" => [{"name" => "bad", "podSpec" => {"restartPolicy" => "Always"}}]}, "must be Never or OnFailure"],
    [{"podSpec" => {"restartPolicy" => "Never"}}, "must be Always"],
    [{"kind" => {"deployment" => false, "daemonset" => true}, "scaling" => {"enabled" => true}}, "requires a Deployment or StatefulSet"],
    [{"scaling" => {"enabled" => true}, "deployment" => {"spec" => {"replicas" => 0}}}, "Remove controller spec.replicas"],
    [{"podDisruptionBudget" => {"enabled" => true}}, "Set exactly one"],
    [{"podDisruptionBudget" => {"enabled" => true, "minAvailable" => 0, "maxUnavailable" => 0}}, "Set exactly one"],
    [{"secrets" => {"enabled" => true, "secretStore" => {"name" => "test"}}}, "requires ExternalSecret data or dataFrom"],
    [{"gatewayAPI" => {"enabled" => true, "gateways" => [{"name" => "bad"}]}}, "spec.gatewayClassName is required"],
    [{"gatewayAPI" => {"enabled" => true, "httpRoutes" => [{"name" => "bad", "gatewayName" => "shared"}]}}, "servicePort or spec.rules is required"],
    [{"networkPolicy" => {"enabled" => true, "policies" => [{"name" => "bad"}]}}, "spec.policyTypes is required"],
    [{"envFromFile" => {"enabled" => true, "secrets" => [{}]}}, "envFromFile.secrets[].name is required"]
  ].each do |values, error|
    render(values, version, error: error)
  end
end

VERSIONS.each do |version|
  manifests = {}
  environment_matrix(version, manifests)
  workload_matrix(version, manifests)
  check_integrations(version, manifests)
  check_networking(version, manifests)
  check_app_resources(version, manifests)
  check_invalid_values(version)
  Dir.glob(File.join(ROOT, "examples", "*.values.yaml")).each do |example|
    render(YAML.load_file(example), version).each { |doc| manifests[YAML.dump(doc)] = true }
  end
  puts "#{version}: 256 environment combinations, 32 workload combinations, integrations, examples and 19 rejection cases passed"
  if ARGV.include?("--schemas")
    schema_input = manifests.keys.join
    output, status = Open3.capture2e(
      "kubeconform", "-strict", "-summary", "-kubernetes-version", version,
      "-skip", CUSTOM_KINDS.join(","), stdin_data: schema_input
    )
    puts output
    abort "Schema validation failed for #{version}" unless status.success?
  end
end
