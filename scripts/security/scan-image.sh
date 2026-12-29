#!/bin/bash

set -euo pipefail

AWS_REGION="${AWS_REGION:-ap-south-1}"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-559148370687}"
ECR_REPOSITORY="${ECR_REPOSITORY:-devsecops-flask-app}"
IMAGE_TAG="${IMAGE_TAG:-lesson11-v1}"

ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
IMAGE_URI="${ECR_REGISTRY}/${ECR_REPOSITORY}:${IMAGE_TAG}"

REPORT_DIR="reports/lesson-12"

mkdir -p "$REPORT_DIR"

echo "======================================"
echo "AWS DevSecOps - Trivy Image Scan"
echo "======================================"

echo "Image: $IMAGE_URI"

echo
echo "Step 1: Scanning image for vulnerabilities"

trivy image \
  --scanners vuln \
  --format table \
  "$IMAGE_URI"

echo
echo "Step 2: Generating JSON vulnerability report"

trivy image \
  --scanners vuln \
  --format json \
  --output "$REPORT_DIR/trivy-image-report.json" \
  "$IMAGE_URI"

echo
echo "Step 3: Generating CycloneDX SBOM"

trivy image \
  --format cyclonedx \
  --output "$REPORT_DIR/trivy-image-sbom.cdx.json" \
  "$IMAGE_URI"

echo
echo "Step 4: Enforcing High/Critical security gate"

set +e

trivy image \
  --scanners vuln \
  --severity HIGH,CRITICAL \
  --exit-code 1 \
  "$IMAGE_URI"

GATE_STATUS=$?

set -e

echo
echo "======================================"

if [ "$GATE_STATUS" -eq 0 ]; then
    echo "SECURITY GATE: PASSED"
else
    echo "SECURITY GATE: FAILED"
    echo "Review High/Critical findings before proceeding."
fi

echo "Reports saved in: $REPORT_DIR"
echo "======================================"

exit "$GATE_STATUS"
