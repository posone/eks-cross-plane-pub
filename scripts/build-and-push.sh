#!/usr/bin/env bash
set -euo pipefail

REGION="${AWS_REGION:-eu-central-1}"
REPO_NAME="${REPO_NAME:-sample-api}"
IMAGE_TAG="${IMAGE_TAG:-$(git -C "$(dirname "${BASH_SOURCE[0]}")/.." rev-parse --short HEAD 2>/dev/null || date +%Y%m%d%H%M%S)}"
APP_DIR="${APP_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../apps/sample-api/app" && pwd)}"
DRY_RUN="${DRY_RUN:-false}"

usage() {
  cat <<'EOF'
Usage: build-and-push.sh [--region eu-central-1] [--repo sample-api] [--tag v1] [--app-dir path] [--dry-run]

Build the sample FastAPI app image and push it to ECR.

If the repository does not exist, the script creates it automatically.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --region)
      REGION="$2"
      shift 2
      ;;
    --repo)
      REPO_NAME="$2"
      shift 2
      ;;
    --tag)
      IMAGE_TAG="$2"
      shift 2
      ;;
    --app-dir)
      APP_DIR="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
ECR_URL="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"
IMAGE_URI="${ECR_URL}/${REPO_NAME}:${IMAGE_TAG}"
LATEST_URI="${ECR_URL}/${REPO_NAME}:latest"

if [[ "$DRY_RUN" == "true" ]]; then
  cat <<EOF
DRY RUN
Region: ${REGION}
Repository: ${REPO_NAME}
Image tag: ${IMAGE_TAG}
App dir: ${APP_DIR}
Account ID: ${ACCOUNT_ID}
Final image URI: ${IMAGE_URI}
Latest image URI: ${LATEST_URI}

Commands that would run:
  aws ecr describe-repositories --repository-names "${REPO_NAME}" --region "${REGION}"
  aws ecr create-repository --repository-name "${REPO_NAME}" --region "${REGION}" --image-scanning-configuration scanOnPush=true --encryption-configuration encryptionType=AES256
  aws ecr get-login-password --region "${REGION}" | docker login --username AWS --password-stdin "${ECR_URL}"
  docker buildx build --platform linux/amd64 --tag "${IMAGE_URI}" --tag "${LATEST_URI}" --push "${APP_DIR}"
EOF
  exit 0
fi

if ! aws ecr describe-repositories --repository-names "$REPO_NAME" --region "$REGION" >/dev/null 2>&1; then
  echo "Repository ${REPO_NAME} does not exist in ${REGION}. Creating it..."
  aws ecr create-repository \
    --repository-name "$REPO_NAME" \
    --region "$REGION" \
    --image-scanning-configuration scanOnPush=true \
    --encryption-configuration encryptionType=AES256 >/dev/null
fi

echo "Logging in to ECR..."
aws ecr get-login-password --region "$REGION" \
  | docker login --username AWS --password-stdin "$ECR_URL"

echo "Building and pushing linux/amd64 image for ${REPO_NAME}..."
docker buildx build --platform linux/amd64 \
  --tag "$IMAGE_URI" \
  --tag "$LATEST_URI" \
  --push \
  "$APP_DIR"

echo
printf 'IMAGE_URI=%s\n' "$IMAGE_URI"
printf 'LATEST_URI=%s\n' "$LATEST_URI"
