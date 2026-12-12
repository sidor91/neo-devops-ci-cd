{{- define "django-app.name" -}}
{{- .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "django-app.fullname" -}}
{{- if contains .Chart.Name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{- define "django-app.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: {{ include "django-app.name" . }}
{{- end }}

{{- define "django-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "django-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "django-app.postgresName" -}}
{{- printf "%s-postgresql" (include "django-app.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "django-app.postgresSelectorLabels" -}}
app.kubernetes.io/name: postgresql
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "django-app.postgresHost" -}}
{{- if .Values.config.POSTGRES_HOST }}
{{- .Values.config.POSTGRES_HOST }}
{{- else }}
{{- include "django-app.postgresName" . }}
{{- end }}
{{- end }}

{{- define "django-app.storageClassName" -}}
{{- if .Values.postgresql.storage.storageClassName }}
{{- .Values.postgresql.storage.storageClassName }}
{{- else if .Values.postgresql.storage.createStorageClass }}
{{- printf "%s-gp3" (include "django-app.fullname" .) }}
{{- end }}
{{- end }}

{{- define "django-app.secretName" -}}
{{- .Values.secrets.existingSecret | default (printf "%s-secret" (include "django-app.fullname" .)) }}
{{- end }}
