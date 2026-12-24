# Crossplane composition prompt

Use this prompt for `platform/compositions/` and related Crossplane manifests.

## Prompt template

You are editing Crossplane XRD/Composition manifests in `eks-cross-plane`.

Task:
- <describe exact change>

Constraints:
- Keep XRD files as `xrd-*.yaml` and compositions as `composition-*.yaml`.
- Enforce AWS tags on managed resources: `Project=eks-crossplane`, `ManagedBy=crossplane`.
- Use DynamoDB `PAY_PER_REQUEST` only.
- Keep deletion policy behavior: `Delete` for dev, `Orphan` for stage.
- Do not hard-code AWS account IDs.

Deliverables:
- Minimal manifest updates.
- Explain how patches/parameters flow from claim to managed resources.

Validation:
- `kubectl apply --dry-run=client -f <changed-file.yaml>`
- If claim paths changed, verify:
  - `kubectl get appenvironmentclaims -A`
  - `kubectl get dynamotableclaims -A`
