{{- define "application.podTemplate" -}}
{{- $root := .root -}}
{{- $config := .config -}}
{{- $pod := deepCopy ($config.podSpec | default dict) -}}
{{- $container := deepCopy ($config.containerSpec | default dict) -}}
{{- $image := $config.image -}}
{{- $name := include "application.fullname" $root -}}
{{- $imageRef := printf "%s:%s" ($image.repository | default "nginx") (get $image "tag" | toString | default "latest") -}}
{{- with $image.digest -}}
  {{- $imageRef = printf "%s@%s" (required "image.repository is required with image.digest" $image.repository) . -}}
{{- end -}}
{{- $defaults := dict "name" (.containerName | default $name) "image" $imageRef "imagePullPolicy" ($image.pullPolicy | default "Always") -}}
{{- with $config.container.command }}
  {{- if kindIs "string" . }}
    {{- $_ := set $defaults "command" (list "/bin/sh" "-c" .) -}}
  {{- else }}
    {{- $_ := set $defaults "command" . -}}
  {{- end }}
{{- end }}
{{- with (default $image.args $config.container.args) }}{{- $_ := set $defaults "args" . -}}{{- end }}
{{- with $config.workingDir }}{{- $_ := set $defaults "workingDir" . -}}{{- end }}
{{- with $config.resource.value }}{{- $_ := set $defaults "resources" . -}}{{- end }}
{{- $security := omit ($config.securityContext | default dict) "readOnlyRootFilesystem" -}}
{{- $containerSecurity := dict -}}
{{- if hasKey ($config.securityContext | default dict) "readOnlyRootFilesystem" }}
  {{- $_ := set $containerSecurity "readOnlyRootFilesystem" $config.securityContext.readOnlyRootFilesystem -}}
{{- end }}
{{- $containerSecurity = mergeOverwrite $containerSecurity ($config.containerSecurityContext | default dict) -}}
{{- with $containerSecurity }}{{- $_ := set $defaults "securityContext" . -}}{{- end }}
{{- $ports := list -}}
{{- range $portName, $number := $config.containerPort }}
  {{- $ports = append $ports (dict "name" $portName "containerPort" $number "protocol" ($config.service.protocol | default "TCP")) -}}
{{- end }}
{{- with $ports }}{{- $_ := set $defaults "ports" . -}}{{- end }}
{{- if $config.kubeProbe.enabled }}
  {{- with $config.kubeProbe.liveness }}{{- $_ := set $defaults "livenessProbe" . -}}{{- end }}
  {{- with $config.kubeProbe.readiness }}{{- $_ := set $defaults "readinessProbe" . -}}{{- end }}
  {{- with (default $config.kubeProbe.statrupProbe $config.kubeProbe.startupProbe) }}{{- $_ := set $defaults "startupProbe" . -}}{{- end }}
{{- end }}
{{- $container = mergeOverwrite $defaults $container -}}
{{- include "env.configurePod" (dict "config" $config "container" $container "pod" $pod "name" $name "secrets" $root.Values.secrets "persistence" .persistence) -}}
{{- $_ := set $pod "containers" (prepend ($pod.containers | default list) $container) -}}
{{- $podDefaults := dict -}}
{{- if $root.Values.serviceAccount.enabled }}
  {{- $_ := set $podDefaults "serviceAccountName" $name -}}
{{- end }}
{{- with $root.Values.serviceAccount.name }}{{- $_ := set $podDefaults "serviceAccountName" . -}}{{- end }}
{{- if .hook }}{{- $_ := unset $podDefaults "serviceAccountName" -}}{{- end }}
{{- with $image.pullSecrets }}
  {{- $pullSecrets := . -}}
  {{- if kindIs "string" . }}{{- $pullSecrets = list . -}}{{- end }}
  {{- $refs := list -}}
  {{- range $pullSecrets }}
    {{- $refs = append $refs (dict "name" .) -}}
  {{- end }}
  {{- $_ := set $podDefaults "imagePullSecrets" $refs -}}
{{- end }}
{{- with $security }}{{- $_ := set $podDefaults "securityContext" . -}}{{- end }}
{{- range $field := list "nodeSelector" "affinity" "tolerations" }}
  {{- with get $config $field }}{{- $_ := set $podDefaults $field . -}}{{- end }}
{{- end }}
{{- $pod = mergeOverwrite $podDefaults $pod -}}
{{- if .batch }}
  {{- $policy := $pod.restartPolicy | default .restartPolicy -}}
  {{- if not (has $policy (list "Never" "OnFailure")) }}
    {{- fail "Job and CronJob podSpec.restartPolicy must be Never or OnFailure" -}}
  {{- end }}
  {{- $_ := set $pod "restartPolicy" $policy -}}
{{- else if and $pod.restartPolicy (ne $pod.restartPolicy "Always") }}
  {{- fail "Deployment, StatefulSet and DaemonSet podSpec.restartPolicy must be Always" -}}
{{- end }}
{{- $labels := merge (include "common.labels" $root | fromYaml) ($config.podLabels | default dict) -}}
{{- if .batch }}{{- $_ := unset $labels "app.kubernetes.io/part-of" -}}{{- end }}
metadata:
  labels:
    {{- toYaml $labels | nindent 4 }}
  {{- with $config.podAnnotations }}
  annotations:
    {{- tpl (toYaml .) $root | nindent 4 }}
  {{- end }}
spec:
  {{- toYaml $pod | nindent 2 }}
{{- end }}
