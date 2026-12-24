# Terraform change prompt

Use this prompt when changing files under `infra/terraform/`.

## Prompt template

You are editing Terraform for the `eks-cross-plane` repository.

Task:
- <describe exact change>

Constraints:
- Run from `infra/terraform/envs/dev/`.
- Keep `required_providers` only in `versions.tf`.
- Keep `providers.tf` limited to `provider {}` blocks.
- Preserve cost guardrails (no NAT Gateway, keep small node sizing unless explicitly asked).
- Do not add static credentials or hard-coded account IDs.

Deliverables:
- Minimal file edits only.
- Short summary of changed resources and outputs impact.

Validation:
- `terraform fmt -check -recursive`
- `terraform validate`
