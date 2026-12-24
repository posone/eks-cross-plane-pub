# Argo CD app debug prompt

Use this prompt to investigate sync/health issues under `clusters/` or `platform/argocd/`.

## Prompt template

You are debugging Argo CD behavior in `eks-cross-plane`.

Problem statement:
- <describe observed issue>

Scope:
- Check App-of-Apps wiring and application manifests only.
- Respect sync ordering with waves:
  1. crossplane
  2. compositions
  3. app claims

Constraints:
- Preserve auto-sync, prune, and self-heal unless explicitly requested.
- Do not apply unrelated refactors.

Deliverables:
- Root cause hypothesis with supporting manifest references.
- Minimal fix proposal (or applied fix if requested).

Validation:
- `kubectl get applications -n argocd`
- `kubectl get pods -n argocd`
