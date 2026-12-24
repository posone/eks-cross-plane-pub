# Architecture

## Overview

This project builds a self-service platform where a developer commits a Kubernetes claim YAML and Argo CD + Crossplane take care of provisioning all AWS infrastructure and Kubernetes objects needed to run an application.

The architecture below describes the intended target state for this repo. Some manifests are still planned and will be added incrementally.

```
Developer
   │
   │  git push  (AppEnvironmentClaim YAML)
   ▼
GitHub repo (this repo)
   │
   │  watches / syncs
   ▼
Argo CD  ─────────────────────────────────────────────────────┐
   │                                                           │
   │  kubectl apply                                            │ App of Apps
   ▼                                                           │ syncs platform +
Crossplane (running in EKS)  ◄─────────────────────────────── ┘ app manifests
   │
   │  AWS API calls (via IRSA)
   ▼
AWS
  ├── DynamoDB table  (per environment)
  ├── IAM Role + Policy  (scoped to that table, bound to K8s ServiceAccount)
  └── (future) SQS, S3, ...
```

---

## Components

### Terraform layer (`infra/terraform/`)

Manages the long-lived cluster infrastructure. Run once (or rarely):

| Resource | Module | Notes |
|---|---|---|
| VPC | `terraform-aws-modules/vpc` | Public subnets with auto-assigned IPv4 addresses, no NAT Gateway |
| EKS cluster | `terraform-aws-modules/eks` | v1.35, OIDC enabled, IRSA on |
| Node group | managed node group | `t3.small`, min 1 / max 2 nodes |

OIDC provider ARN is exported as a Terraform output and used to wire IRSA for Crossplane and for app workloads.

### Crossplane layer (`platform/crossplane/`, `platform/compositions/`)

Crossplane runs inside EKS and acts as an AWS resource reconciler.

The files shown here are the expected names for the next implementation step:

```
platform/compositions/
  xrd-app-environment.yaml        ← CompositeResourceDefinition (the "API type")
  composition-app-environment.yaml ← How to fulfil the claim (what to provision)
  xrd-dynamo-table.yaml
  composition-dynamo-table.yaml
```

**Auth:** Crossplane's AWS provider is authenticated via IRSA — an IAM role is bound to the `crossplane-system/provider-aws` ServiceAccount. No static AWS keys anywhere.

**XAppEnvironment Composition** creates, in order:
1. Kubernetes `Namespace` (`sample-api-dev` or `sample-api-stage`)
2. `DynamoDB Table` via `Table` managed resource (on-demand billing, tagged)
3. `IAM Role` with a trust policy scoped to the app's K8s ServiceAccount
4. `IAM Policy` allowing DynamoDB CRUD on that specific table ARN
5. Kubernetes `ConfigMap` with `DYNAMO_TABLE_NAME` (published as a connection detail)
6. Kubernetes `ServiceAccount` annotated with the IAM role ARN

**Claim parameters:**

```yaml
apiVersion: platform.example.com/v1alpha1
kind: AppEnvironmentClaim
metadata:
  name: sample-api
  namespace: sample-api-dev
spec:
  env: dev               # dev | stage
  appName: sample-api
  tableKeyAttribute: pk  # DynamoDB partition key name
```

### Argo CD layer (`clusters/dev/`, `platform/argocd/`)

Uses the **App of Apps** pattern:

Root and child Applications are planned under these paths:

```
clusters/dev/apps/root-app.yaml   ← Single Application pointing at clusters/dev/apps/
  ├── platform-argocd.yaml        ← Argo CD itself (wave 0)
  ├── platform-crossplane.yaml    ← Crossplane + ProviderConfig (wave 1)
  ├── platform-compositions.yaml  ← XRDs + Compositions (wave 2)
  ├── app-sample-api-dev.yaml     ← sample-api claim + manifests, dev (wave 3)
  └── app-sample-api-stage.yaml   ← sample-api claim + manifests, stage (wave 3)
```

Sync waves ensure Crossplane CRDs exist before claims are applied.

### Sample application (`apps/sample-api/`)

A minimal FastAPI app that reads/writes to DynamoDB via the AWS SDK.

```
apps/sample-api/
  app/
    main.py          ← FastAPI app (GET /healthz, POST /items, GET /items/{key})
    requirements.txt
    Dockerfile       ← multi-stage, non-root
  manifests/base/
    deployment.yaml
    service.yaml
    serviceaccount.yaml   ← annotated with eks.amazonaws.com/role-arn
    configmap.yaml        ← DYNAMO_TABLE_NAME (written by Composition)
    claim-dev.yaml        ← AppEnvironmentClaim for dev
    claim-stage.yaml      ← AppEnvironmentClaim for stage
```

AWS credentials reach the app **only** via IRSA — the pod's ServiceAccount token is exchanged for AWS credentials by the EKS credential webhook. No secrets, no env vars with keys.

---

## Control-plane flow (happy path)

```
1. Developer opens PR adding claim-dev.yaml
2. PR merged → Argo CD detects Git change (polling or webhook)
3. Argo CD applies AppEnvironmentClaim to EKS
4. Crossplane Composition reconciler sees new claim
5. Crossplane calls AWS APIs:
     - Creates DynamoDB table
     - Creates IAM Role + Policy
6. Crossplane writes connection details (table name) into a ConfigMap
7. Crossplane creates Namespace + annotated ServiceAccount
8. Argo CD applies Deployment (Deployment references ConfigMap + ServiceAccount)
9. Pod starts, IRSA injects AWS credentials, app reads/writes DynamoDB
```

---

## Networking

```
AWS Region (eu-central-1)
└── VPC 10.0.0.0/16
    ├── Public subnet A (10.0.64.0/19)  az-a
    │     └── EKS node(s)
    ├── Public subnet B (10.0.96.0/19)  az-b
    └── (Private subnets defined but unused — no NAT Gateway)
```

EKS API server endpoint is public (required for Argo CD reconciliation from anywhere). No NAT Gateway to minimise costs.

DynamoDB is accessed via the public AWS endpoint (or VPC endpoint if added later).

---

## IAM / Security model

| Component | How it gets AWS creds |
|---|---|
| Terraform (local) | `aws configure` / SSO on dev machine |
| Crossplane AWS provider | IRSA role bound to `crossplane-system/provider-aws` SA |
| sample-api pods | IRSA role bound to `sample-api-{env}/sample-api` SA |

Each IRSA role has a **least-privilege** policy:
- Crossplane role: permissions to manage DynamoDB, IAM roles/policies it creates (scoped by tag/path)
- App role: `dynamodb:GetItem`, `dynamodb:PutItem`, `dynamodb:DeleteItem`, `dynamodb:Query` on one specific table ARN

---

## Environment matrix

| | `dev` | `stage` |
|---|---|---|
| Namespace | `sample-api-dev` | `sample-api-stage` |
| DynamoDB table | `sample-api-dev` | `sample-api-stage` |
| Crossplane deletion policy | `Delete` | `Orphan` |
| Argo CD sync | auto | manual |

---

## Cost estimate (running 8 hrs/day, 20 days/month)

| Resource | ~Cost |
|---|---|
| EKS control plane | ~$19/month |
| 1× t3.small node | ~$5/month |
| DynamoDB (light traffic) | <$1/month |
| Data transfer | ~$1/month |
| **Total** | **~$26/month** |

Full month always-on: ~$80. Well within the $200–300 budget for several months of learning.
