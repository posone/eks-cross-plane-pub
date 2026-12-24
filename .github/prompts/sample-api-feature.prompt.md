# Sample API feature prompt

Use this prompt for changes under `apps/sample-api/`.

## Prompt template

You are implementing a focused FastAPI change in `apps/sample-api`.

Task:
- <describe endpoint or behavior change>

Constraints:
- Keep AWS auth through IRSA only.
- Do not introduce `.env` secrets or static AWS keys.
- Preserve `DYNAMO_TABLE_NAME` as environment-driven configuration.
- Keep container/runtime assumptions compatible with existing manifests.

Deliverables:
- Minimal code and manifest updates required by the task.
- Short note about backward compatibility and rollout impact.

Validation:
- Verify endpoint behavior locally or in-cluster per current workflow.
- Ensure Kubernetes manifests referencing the app remain consistent.
