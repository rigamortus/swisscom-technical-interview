# DevOps Technical Assessment

**Role:**  DevOps Engineer
**Format:** Take-home exercise followed by an interview walkthrough
**Time expectation, submission deadline and interview length:** as stated in your invitation

## Introduction

In this assessment you design a production-ready DevSecOps approach for a supplied URL-shortener system made of three backend containers. We are interested in sound engineering judgement across delivery, security, operations, monitoring, and recovery, not in a specific toolchain.

The strongest solutions make risks explicit, automate the path to production, and stay operable when change or failure occurs.

## 1. Your brief

You receive the source code and container build files for a URL-shortener system:

- **shortener** service (Java / Spring Boot)
- **statistics** service (Java / Spring Boot)
- **redirect** service (Go)

The repository also contains their REST API descriptions and a local `docker-compose.yml`. The services depend on PostgreSQL, Kafka, Redis, and Keycloak. See `README.md` for the architecture overview and how to run the system locally.

Treat the system as junior-developed software. It may contain insecure defaults, exposed endpoints, secrets on the file system, vulnerable dependencies, or other production-readiness gaps. Design and, where practical, implement the delivery and operating model required to run it safely in production.

You may choose the platform, cloud or local environment, automation tools, and deployment pattern. Explain the trade-offs behind your choices and state your assumptions where the supplied material is incomplete.

## 2. Rules

| Phase | What is allowed |
|-------|-----------------|
| **Take-home** | AI tools, internet search, documentation, and other normal engineering resources are permitted. You must understand and be able to defend everything you submit. |
| **Interview** | You may show and run your submitted artifacts. **AI assistants and other real-time answer-generation tools must not be used.** The explanation and follow-up discussion must be your own. |

- **Technology choice:** No specific cloud, CI/CD system, infrastructure-as-code tool, GitOps controller, or configuration-management product is required.
- **Cost and access:** You are not expected to buy any services. A local cluster, free tier, mock environment, or design-only demonstration is fine, as long as you state the constraints.

## 3. Scope and requirements

Your solution must cover the full DevSecOps lifecycle: source and artifact handling, deployment, operation, monitoring, maintenance, and urgent remediation.

### 3.1 Delivery and infrastructure

- Define the target runtime architecture and the boundary between application, platform, and external services.
- Automate infrastructure and configuration using an appropriate approach, such as Terraform, GitOps, Helm, Ansible, or a justified alternative.
- Provide a repeatable CI/CD flow for build or image intake, validation, promotion, deployment, and rollback.

### 3.2 Security controls

- Assess the supplied code, images, and deployment configuration for vulnerabilities, embedded secrets, insecure settings, excessive privileges, and unnecessary exposed endpoints.
- Describe preventive and detective controls across image scanning, dependency (software-composition) analysis, secret handling, access control, network exposure, and runtime hardening.
- Explain how security findings block the delivery flow, raise a warning, or create an explicit exception.

### 3.3 Release, maintenance, and recovery

- Select and justify a deployment strategy, for example rolling, canary, or blue-green.
- Define the process for routine patching, dependency updates, image refreshes, and configuration changes.
- Describe the expedited hotfix path, including validation, approval, deployment, rollback, and post-fix follow-up.
- Address failure handling, backups or state recovery where applicable, and restoration of service.

### 3.4 Operations and observability

- Define health checks, logs, metrics, traces where useful, dashboards, and actionable alerts.
- Identify service indicators and operational symptoms that show availability, latency, errors, saturation, and deployment health.
- Explain ownership, incident triage, the diagnostic workflow, and how operational learning feeds back into delivery.

## 4. What to submit

Keep it concise, but complete enough for another engineer to understand, review, and reproduce your approach.

- **Source repository:** configuration, scripts, pipeline definitions, infrastructure code, Helm charts or equivalent artifacts, plus a clear README.
- **Architecture and flow:** a diagram or short presentation showing the target architecture, delivery sequence, security gates, and operating model.
- **Decision record:** assumptions, trade-offs, known limitations, risks not addressed, and the next improvements you would make with more time.
- **Traceability:** references to all source code and artifacts you use in the walkthrough.

## 5. Interview walkthrough

The interview focuses on your ownership of the solution rather than on presentation polish. Expect the following sequence:

1. **Context and assumptions:** summarize the system, constraints, and target environment.
2. **Architecture and pipeline:** walk through the path from artifact to production.
3. **Security review:** identify likely weaknesses and show where controls are enforced.
4. **Operations scenario:** explain monitoring, patching, incident response, and rollback.
5. **Challenge questions or demonstration:** adapt your design to a failure, vulnerability, or urgent hotfix scenario.

## 6. What we look for

| Area | Evidence |
|------|----------|
| Architecture and automation | Repeatability, infrastructure as code, pipeline quality, promotion and rollback |
| Security engineering | Risk discovery, secrets, scanning, hardening, and exposure control |
| Reliability and operations | Observability, failure handling, patching, and recovery |
| Release and hotfix design | Safe rollout, speed, validation, rollback, and follow-up |
| Reasoning and communication | Trade-offs, assumptions, ownership, and clarity under challenge |
| Practical implementation | Quality and reproducibility of code, charts, configuration, or demo |