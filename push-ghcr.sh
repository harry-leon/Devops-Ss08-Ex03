#!/bin/bash
set -euo pipefail

# ==============================================================================
# Script: push-ghcr.sh
# Description: Build, tag, and push payment-service:1.0.0 to GitHub Container Registry (GHCR)
# Author: harry-leon
# ==============================================================================

GITHUB_USER="${GITHUB_USER:-harry-leon}"
IMAGE_NAME="payment-service"
IMAGE_TAG="1.0.0"
REGISTRY="ghcr.io"
FULL_IMAGE="${REGISTRY}/${GITHUB_USER}/${IMAGE_NAME}:${IMAGE_TAG}"

echo "[1/4] Checking prerequisites..."
if ! command -v docker >/dev/null 2>&1; then
    echo "Error: docker is not installed or not in PATH." >&2
    exit 1
fi

if [ -z "${CR_PAT:-}" ]; then
    echo "Error: CR_PAT environment variable is not set." >&2
    echo "Please export your GitHub Personal Access Token (with write:packages scope):" >&2
    echo "  export CR_PAT=ghp_xxxxxxxxxxxxxxxxxxxx" >&2
    exit 1
fi

echo "[2/4] Authenticating with ${REGISTRY} as ${GITHUB_USER}..."
echo "${CR_PAT}" | docker login "${REGISTRY}" -u "${GITHUB_USER}" --password-stdin

echo "[3/4] Building and tagging image ${FULL_IMAGE}..."
docker build -t "${IMAGE_NAME}:${IMAGE_TAG}" .
docker tag "${IMAGE_NAME}:${IMAGE_TAG}" "${FULL_IMAGE}"

echo "[4/4] Pushing ${FULL_IMAGE} to ${REGISTRY}..."
docker push "${FULL_IMAGE}"

echo "Success! Image pushed to ${FULL_IMAGE}"
echo "Verify at: https://github.com/${GITHUB_USER}?tab=packages"
