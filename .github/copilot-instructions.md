# GitHub Copilot Instructions

## Project overview

This is a **learning/portfolio project** building a self-service "Internal Developer Platform" on AWS using:
- **EKS** (Kubernetes on AWS) provisioned via Terraform
- **Crossplane** for infrastructure-as-code via Kubernetes CRDs
- **Argo CD** for GitOps (this repo is the GitOps source)
- **Python FastAPI** as the sample application
- **DynamoDB** as the backing datastore (on-demand billing, cheap for labs)
- **IRSA** (IAM Roles for Service Accounts) for secure, workload-level AWS access

The **developer experience goal**: a developer commits an `AppEnvironmentClaim` YAML to Git, Argo CD applies it, and Crossplane automatically provisions the AWS resources (DynamoDB table, IAM role) and Kubernetes objects (namespace, ServiceAccount) needed to run their app.

Two namespaces are used: `dev` and `stage`, both inside a single EKS cluster.

## Repo structure

```
infra/terraform/          # EKS + VPC provisioning (Terraform)
  envs/dev/               # Root module — run terraform commands here
  modules/eks/            # Reusable EKS + VPC module

clusters/dev/             # Argo CD root "App of Apps" manifests
  apps/                   # One Argo CD Application per platform component / app

platform/
  argocd/                 # Argo CD install manifests or Helm values
  crossplane/             # Crossplane install manifests, ProviderConfig
  compositions/           # XRDs (CompositeResourceDefinitions) + Compositions

apps/sample-api/
  app/                    # FastAPI application source code
  manifests/base/         # Kubernetes manifests (Deployment, Service, SA, AppEnvClaim)
```

Some of these directories are still empty placeholders. When you add the first manifest for a path referenced here, keep the README and architecture doc in sync.

## Conventions

### Terraform
- All Terraform commands are run from `infra/terraform/envs/dev/`.
- `required_providers` lives in `versions.tf` only — never duplicate it in `providers.tf`.
- `providers.tf` contains only `provider {}` blocks.
- `outputs.tf` exposes cluster name, endpoint, and OIDC provider ARN.
- EKS nodes use `t3.small` to minimise cost; autoscaling min=1, max=2.
- NAT Gateway is disabled (public subnets only) to avoid standing costs.
- Default AWS region is `eu-central-1`.

### Crossplane
- AWS provider is authenticated via **IRSA** (not static keys).
- XRDs live in `platform/compositions/` as `xrd-*.yaml`.
- Compositions live alongside XRDs as `composition-*.yaml`.
- All Crossplane-managed AWS resources must carry tags: `Project=eks-crossplane`, `ManagedBy=crossplane`.
- DynamoDB tables use `PAY_PER_REQUEST` billing only (no provisioned capacity).
- Deletion policy on Crossplane resources: `Delete` for dev, `Orphan` for stage.

### Argo CD / GitOps
- The root app (`clusters/dev/`) uses the App of Apps pattern.
- Each sub-app syncs from a path in this repo.
- Auto-sync is enabled; prune is enabled; self-heal is enabled.
- Sync waves are used to order: crossplane (wave 1) → compositions (wave 2) → app claims (wave 3).

### Kubernetes manifests
- Namespace names: `sample-api-dev`, `sample-api-stage`.
- ServiceAccounts are annotated with `eks.amazonaws.com/role-arn` for IRSA.
- Claims reference environment via a parameter (`env: dev` or `env: stage`).
- No hard-coded AWS account IDs in manifests — use Crossplane EnvironmentConfig or patches.

### FastAPI app (`apps/sample-api/app/`)
- Python 3.12, FastAPI, `boto3` for DynamoDB access.
- AWS credentials come exclusively from IRSA (no `.env` files, no static keys).
- Table name is injected via the `DYNAMO_TABLE_NAME` environment variable (from a ConfigMap produced by the Composition).
- Endpoints: `GET /healthz`, `POST /items`, `GET /items/{key}`.
- Dockerfile uses multi-stage build; final image is non-root.

## Cost guardrails (important)
- AWS budget: $200-300 total credits.
- EKS control plane costs ~$0.10/hr — **destroy the cluster when not working**.
- Destroy command: `cd infra/terraform/envs/dev && terraform destroy`
- DynamoDB on-demand has no standing cost when idle.

## Tools used
- Terraform >= 1.5
- kubectl, helm, awscli
- crossplane CLI (`up`) optional but useful
- Python 3.12, pip, uvicorn

## Reusable Copilot prompts

Use task-focused prompts from `.github/prompts/` when you need structured help:
- `terraform-change.prompt.md`
- `crossplane-composition.prompt.md`
- `argocd-app-debug.prompt.md`
- `sample-api-feature.prompt.md`

Treat these prompt files as execution templates layered on top of this instruction file, not as replacements.

## What NOT to do
- Do not add NAT Gateways (costly).
- Do not use provisioned DynamoDB capacity.
- Do not commit AWS credentials or `.env` files.
- Do not hardcode AWS account IDs — use data sources or environment variables.
- Do not add RDS/Aurora (out of scope for this project; DynamoDB is the chosen DB).
