{{- range . }}
Target: {{ .Target }}
{{- range .Vulnerabilities }}
{{ .Severity }} {{ .VulnerabilityID }} {{ .PkgName }} {{ .InstalledVersion }} fixed: {{ .FixedVersion }}
{{- end }}
{{- range .Misconfigurations }}
{{ .Severity }} {{ .ID }} {{ .Title }}
{{- end }}
{{- range .Secrets }}
{{ .Severity }} {{ .RuleID }} line {{ .StartLine }}
{{- end }}
{{ end -}}
