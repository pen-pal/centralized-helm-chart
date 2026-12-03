{{- define "env.fromSecret" -}}
{{- if .Values.envFromSecret.enabled }}
  {{- range .Values.envFromSecret.secretNames }}
- extract:
    key: {{ . | quote }}
    decodingStrategy: {{ $.Values.envFromSecret.decodingStrategy | quote }}
  {{- end }}
{{- end }}
{{- end }}

{{- define "env.fromFile" -}}
{{- if .Values.envFromFile.enabled }}
  {{- range .Values.envFromFile.secrets }}
    {{- if not .secretName }}
    {{- $key := .secretKey | default "config.yaml" }}
- secretKey: {{ $key | quote }}
  remoteRef:
    key: {{ .name | quote }}
    property: {{ $key | quote }}
    decodingStrategy: {{ .decodingStrategy | default $.Values.envFromSecret.decodingStrategy | quote }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end }}

{{/* Apply environment sources and file mounts to the supplied Pod and container specs. */}}
{{- define "env.configurePod" -}}
{{- $config := .config -}}
{{- $container := .container -}}
{{- $pod := .pod -}}
{{- $name := .name -}}
{{- $env := $container.env | default list -}}
{{- if $config.extraEnv.enabled }}
  {{- range $key, $value := $config.extraEnv.values }}
    {{- $env = append $env (dict "name" $key "value" (toString $value)) -}}
  {{- end }}
{{- end }}
{{- with $env }}{{- $_ := set $container "env" . -}}{{- end }}
{{- $targetName := $name -}}
{{- if .secrets.enabled }}{{- $targetName = dig "target" "name" $name .secrets.spec -}}{{- end }}
{{- $envFrom := $container.envFrom | default list -}}
{{- if $config.envFromSecret.enabled }}
  {{- $secretNames := $config.envFromSecret.secretNames | default (list $name) -}}
  {{- if .secrets.enabled }}{{- $secretNames = list $targetName -}}{{- end }}
  {{- range $secretNames }}
    {{- $envFrom = append $envFrom (dict "secretRef" (dict "name" .)) -}}
  {{- end }}
{{- end }}
{{- with $envFrom }}{{- $_ := set $container "envFrom" . -}}{{- end }}
{{- $volumes := $pod.volumes | default list -}}
{{- $mounts := $container.volumeMounts | default list -}}
{{- if $config.envFromFile.enabled }}
  {{- range $config.envFromFile.secrets }}
    {{- $key := .secretKey | default "config.yaml" -}}
    {{- $volumeName := required "envFromFile.secrets[].name is required" .name -}}
    {{- $mountPath := printf "%s/%s" (trimSuffix "/" (.mountPath | default "/")) $key -}}
    {{- $volumes = append $volumes (dict "name" $volumeName "secret" (dict "secretName" (.secretName | default $targetName) "items" (list (dict "key" $key "path" $key)))) -}}
    {{- $mounts = append $mounts (dict "name" $volumeName "mountPath" $mountPath "subPath" $key "readOnly" true) -}}
  {{- end }}
{{- end }}
{{- with .persistence }}
  {{- $claim := required "cronjob.persistence.claimName is required" .claimName -}}
  {{- $volumes = append $volumes (dict "name" $claim "persistentVolumeClaim" (dict "claimName" $claim)) -}}
  {{- $mounts = concat $mounts (dig "volumeMount" "volumes" (list) $config | default list) -}}
{{- end }}
{{- with $volumes }}{{- $_ := set $pod "volumes" . -}}{{- end }}
{{- with $mounts }}{{- $_ := set $container "volumeMounts" . -}}{{- end }}
{{- end }}
