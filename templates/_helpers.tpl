{{/* vim: set filetype=mustache: */}}
{{/*
Short application name: app.name, then app.nameOverride, then the release name.
*/}}
{{- define "application.name" -}}
{{- coalesce .Values.app.name .Values.app.nameOverride .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Name of every chart resource: app.fullnameOverride, else the release name,
suffixed with app.nameOverride when set and not already part of the release name.
*/}}
{{- define "application.fullname" -}}
{{- $name := .Values.app.nameOverride -}}
{{- if .Values.app.fullnameOverride }}
{{- .Values.app.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else if or (not $name) (contains $name .Release.Name) }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
Common labels for every resource.
*/}}
{{- define "common.labels" -}}
app.kubernetes.io/name: {{ include "application.fullname" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/instance: {{ include "application.fullname" . }}
app.kubernetes.io/part-of: {{ include "application.fullname" . }}
app.kubernetes.io/version: {{ .Chart.Version | quote }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- range $key, $value := .Values.app.defaultLabels }}
{{ $key }}: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
Common annotations for chart-managed resources.
*/}}
{{- define "common.annotations" -}}
app.kubernetes.io/name: {{ include "application.name" . }}
{{- if .Values.configReloader.enabled }}
reloader.stakater.com/auto: "true"
{{- end }}
{{- end }}

{{/*
Define common selector to be used across the charts
*/}}
{{- define "common.selectorLabels" -}}
app.kubernetes.io/name: {{ include "application.fullname" . }}
app.kubernetes.io/part-of: {{ include "application.fullname" . }}
{{- end }}


{{/*
environment
*/}}
{{- define "application.environment" -}}
{{- default "development" .Values.environment -}}
{{- end -}}

{{/*
find right domain for the environment
*/}}
{{- define "application.domain" -}}
{{- $root := default "test.com" .Values.root_domain -}}
{{- $subdomain := default (include "application.fullname" .) .Values.subdomain -}}
{{- $domains := dict "development" "test.com" "indonesia" "test.com" "alston" "test.com" "nepal" "test.com.np" "production" "test.com" -}}
{{- $environment := include "application.environment" . -}}
{{- printf "%s.%s" $subdomain (default (get $domains $environment) $root) -}}
{{- end -}}

{{- define "application.headlessName" -}}
{{- printf "%s-headless" (include "application.fullname" . | trunc 54 | trimSuffix "-") -}}
{{- end -}}
