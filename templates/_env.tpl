{{/* vim: set filetype=mustache: */}}


{{/* 
Determine the Pod annotations used in the controller 
*/}}
{{- define "env.extraEnv" }}
{{ $app := include "application.fullname" . }}
{{- if .Values.extraEnv.enabled }}
{{- range $key, $value := .Values.extraEnv.values }}
- name: "{{- $key }}"
  value: "{{- $value }}"
{{- end }}
{{- end }}
{{- end }}


{{/* 
Determine the Pod annotations used in the controller 
*/}}
{{- define "env.fromSecret" }}
{{ $namespace := include "common.namespace" . }}
{{ $app := include "application.fullname" . }}
{{ $decodingStrategy := .Values.envFromSecret.decodingStrategy | default  "None" }}
{{ if .Values.envFromSecret.enabled }}
{{ if .Values.envFromSecret.secretNames }}
{{- range $key := .Values.envFromSecret.secretNames }}
- extract:
    key: {{ $key | default $app }}
    decodingStrategy: {{ $decodingStrategy  }}
{{ end }}
{{ end }}
{{ end }}
{{- end }}

{{/* 
Determine the Pod annotations used in the controller 
*/}}
{{- define "env.secret" }}
{{ $app := include "application.fullname" . }}
{{ if .Values.envFromSecret.enabled }}
- secretRef:
    name: {{ $app }}
{{ end }}
{{- end }}



{{/* 
secret environment variables from a file
*/}}
{{- define "env.fromFile" }}
{{- $namespace := include "common.namespace" . }}
{{- $app := include "application.fullname" . }}
{{- $decodingStrategy := .Values.envFromSecret.decodingStrategy | default "None" }}
{{- if .Values.envFromFile.enabled }}
  {{- range .Values.envFromFile.secrets }}
    {{- $secretKey := .secretKey | default "config.yaml" }}
    {{- $mountPath := .mountPath | default "/" }}
    - secretKey: {{ $secretKey }}
      remoteRef:
        key: {{ .name }}
        property: {{ $secretKey }}
        decodingStrategy: {{ .decodingStrategy | default $decodingStrategy }}
  {{- end }}
{{- end }}
{{- end }}


{{/*
env volume based on envFromFile
*/}}
{{- define "env.volumes" }}
{{- $app := include "application.fullname" . }}
{{- if .Values.envFromFile.enabled }}
  {{- range .Values.envFromFile.secrets }}
    {{- $secretName := .name }}
    {{- $secretKey := .secretKey }}
    {{- $mountPath := .mountPath }}
    {{- $mountPath := trimSuffix "/" $mountPath }}
    - name: {{ $secretName }}  # Use the secret name as the volume name
      secret:
        secretName: {{ $app }}
        items:
          - key: {{ $secretKey }}
            path: {{ $secretKey }}  # Mount the key as the filename
  {{- end }}
{{- end }}
{{- end }}

{{/*
env volume mount based on envFromFile
*/}}
{{- define "env.volumeMount" }}
{{- if .Values.envFromFile.enabled }}
  {{- range .Values.envFromFile.secrets }}
    {{- $secretName := .name }}
    {{- $secretKey := .secretKey }}
    {{- $mountPath := .mountPath }}
    {{- $mountPath := trimSuffix "/" $mountPath }}
    - name: {{ $secretName }}  # Use the secret name as the volume name
      mountPath: {{ $mountPath }}/{{ $secretKey }}  # Mount each file at the specified path
      subPath: {{ $secretKey }}  # Each file from the Secret is mounted separately
      readOnly: true
  {{- end }}
{{- end }}
{{- end }}
