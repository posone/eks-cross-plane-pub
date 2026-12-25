# eks-cross-plane

A self-service **Internal Developer Platform** on AWS — EKS + Crossplane + Argo CD + DynamoDB + IRSA.

A developer commits one YAML (`AppEnvironmentClaim`) to Git. Argo CD syncs it, Crossplane provisions the AWS resources, and the app starts with scoped AWS access — no AWS Console, no manual IAM.

> Learning / portfolio project. Budget: ~$200–300 AWS credits.

## Current status

Terraform, Argo CD apps, Crossplane manifests, and sample app manifests are present.

The practical dependency order is:
1. Provision infra via Terraform (EKS, IRSA role for Crossplane, ECR repository).
2. Use Terraform outputs to verify/finalize dependent manifest values.
3. Install Argo CD and let App of Apps reconcile Crossplane + compositions + app manifests.

## What this project covers

| Area | Technology |
|---|---|
| Kubernetes (managed) | Amazon EKS |
| Infrastructure provisioning | Terraform (VPC + EKS) |
| AWS resources as CRDs | Crossplane + AWS Provider |
| GitOps delivery | Argo CD (App of Apps) |
| Secure AWS access | IRSA (IAM Roles for Service Accounts) |
| Sample app | Python / FastAPI |
| Database | DynamoDB (on-demand) |

## Repository layout

```
infra/terraform/
  envs/dev/               ← run terraform commands here
  modules/eks/            ← reusable EKS + VPC module

clusters/dev/
  apps/                   ← Argo CD App of Apps root

platform/
  argocd/                 ← Argo CD install / values
  crossplane/             ← Crossplane install + ProviderConfig
  compositions/           ← XRDs + Compositions (AppEnvironment, DynamoTable)

apps/sample-api/
  app/                    ← FastAPI source code
  manifests/base/         ← K8s manifests + AppEnvironmentClaim
```

## Milestones

- **M0** — Repo + tooling setup
- **M1** — EKS cluster (Terraform) + kubectl access
- **M2** — Crossplane + AWS Provider (IRSA auth)
- **M3** — `XDynamoTable` Composition (DynamoDB table as a CRD)
- **M4** — `XAppEnvironment` Composition (namespace + IRSA + DynamoDB + secret)
- **M5** — Argo CD App of Apps wiring (`dev` + `stage` namespaces)
- **M6** — FastAPI sample app deployed via GitOps claim
- **M7 (optional)** — Guardrails, tags enforcement, multi-tenant patterns

## Prerequisites

```bash
brew install terraform awscli kubectl helm
aws configure   # or use AWS SSO
```

## Deploy The Whole Stack (dev)

Run all commands from repo root unless noted.

### 1. Provision base infrastructure (Terraform)

```bash
cd infra/terraform/envs/dev
terraform init
terraform apply
terraform output
```

Required output values:
- `cluster_name`
- `crossplane_role_arn`
- `ecr_repository_url`

### 2. Configure kubectl for EKS

```bash
aws eks update-kubeconfig --region eu-central-1 --name eks-crossplane-dev
kubectl get nodes
```

### 3. Install Crossplane core controllers

```bash
helm repo add crossplane-stable https://charts.crossplane.io/stable
helm repo update
helm upgrade --install crossplane crossplane-stable/crossplane \
  --namespace crossplane-system --create-namespace
kubectl get pods -n crossplane-system
```

### 4. Configure Crossplane AWS auth (IRSA)

Set `eks.amazonaws.com/role-arn` in `platform/crossplane/controller-config.yaml`
to the exact Terraform output value `crossplane_role_arn`.

Then apply Crossplane provider manifests:

```bash
kubectl apply -f platform/crossplane/controller-config.yaml
kubectl apply -f platform/crossplane/provider-aws.yaml
kubectl apply -f platform/crossplane/provider-config.yaml
kubectl get providers.pkg.crossplane.io
```

### 5. Build and push app image to ECR

```bash
./scripts/build-and-push.sh --region eu-central-1 --repo sample-api --tag "$(git rev-parse --short HEAD)"
```

The script:
- resolves AWS account ID
- creates ECR repository if missing
- builds app image from `apps/sample-api/app`
- pushes both `${tag}` and `latest`

Take the emitted `IMAGE_URI=...` and set it in `apps/sample-api/manifests/base/deployment.yaml`.

### 6. Bootstrap Argo CD and App of Apps

Install Argo CD (official install manifest), then apply repo customizations and root app:

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/v2.12.0/manifests/install.yaml
kubectl apply -n argocd -f platform/argocd/install.yaml
kubectl apply -f clusters/dev/apps/root-app.yaml
```

Note: `clusters/dev/apps/root-app.yaml` tracks `targetRevision: main`.
If you test from a feature branch, merge to `main` (or temporarily change targetRevision).

### 7. Verify stack health

```bash
kubectl get applications -n argocd
kubectl get providers.pkg.crossplane.io
kubectl get appenvironmentclaims -A
kubectl get dynamotableclaims -A
kubectl get pods -n sample-api-dev
```

## Destroy / Cost Cut Runbook

To avoid orphan AWS resources, delete Crossplane claims before destroying EKS.

### 1. Remove GitOps apps (stops auto-recreate)

The root app only recreates the child Applications. `app-sample-api-dev` has `selfHeal` enabled
and would recreate the claim after you delete it, so remove both:

```bash
kubectl delete -f clusters/dev/apps/root-app.yaml --ignore-not-found
kubectl delete -f clusters/dev/apps/app-sample-api-dev.yaml --ignore-not-found
```

### 2. Delete app claims and wait for Crossplane cleanup

```bash
kubectl delete -f apps/sample-api/manifests/base/claim-dev.yaml --ignore-not-found
kubectl get appenvironmentclaims -A
kubectl get dynamotableclaims -A
```

Wait until claim resources are gone.

### 3. Destroy Terraform-managed base infra

```bash
cd infra/terraform/envs/dev
terraform destroy
```

### 4. Optional post-destroy checks

```bash
aws eks list-clusters --region eu-central-1
aws ecr describe-repositories --repository-names sample-api --region eu-central-1
```

## Cost guardrails

- EKS control plane: ~`$0.10/hr` (~`$72/month` if left running)
- Worker nodes: 2 × `t3.medium` (default `desired_size = 2`), ~`$0.10/hr` together in `eu-central-1`
- EBS volumes and public IPv4 addresses: ~`$0.01/hr`
- **Total: ~`$0.20/hr`**: about `$1.50–2` for an 8-hour session and about `$145–150/month` if left running (prices are approximate and region-dependent)
- DynamoDB on-demand: near-zero when idle
- No NAT Gateway (public subnets only)
- Prefer short-lived sessions: create, test, destroy in the same day when possible
- Set an AWS Budget alert at `$100`

## AI assistant workflow

This repository includes reusable AI prompts:

- [.github/prompts/](.github/prompts/) — task-focused prompts for Terraform, Crossplane, Argo CD, and the sample app

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for component diagram and data/control-plane flow.

