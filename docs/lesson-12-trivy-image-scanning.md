
# Lesson 12 – Trivy Container Image Security Scanning

## Objective

Use Aqua Security Trivy to scan the Flask Docker image stored in Amazon ECR. Identify container image vulnerabilities, generate security reports and enforce a High/Critical vulnerability security gate.

## AWS Resources

- Region: ap-south-1
- AWS Account: 559148370687
- ECR Repository: devsecops-flask-app
- Image Tag: lesson11-v1
- Workstation IAM Role: devsecops-workstation-ec2-role
- Workstation EC2: Existing workstation instance

## NAT Gateway

NAT Gateway is not required when the workstation has public internet connectivity through its public subnet and Internet Gateway route.

## 1. Verify Tools

```bash
trivy --version
sudo docker --version
aws sts get-caller-identity
```

## 2. Configure ECR Variables

```bash
export AWS_REGION=ap-south-1
export AWS_ACCOUNT_ID=559148370687
export ECR_REPOSITORY=devsecops-flask-app
export IMAGE_TAG=lesson11-v1

export ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
export IMAGE_URI="${ECR_REGISTRY}/${ECR_REPOSITORY}:${IMAGE_TAG}"
```

## 3. Verify ECR Image

```bash
aws ecr describe-images \
  --repository-name "$ECR_REPOSITORY" \
  --image-ids imageTag="$IMAGE_TAG" \
  --region "$AWS_REGION"
```

## 4. Authenticate and Pull Image

```bash
aws ecr get-login-password --region "$AWS_REGION" \
  | sudo docker login \
      --username AWS \
      --password-stdin "$ECR_REGISTRY"

sudo docker pull "$IMAGE_URI"
sudo docker images
```

## 5. Scan Image

```bash
trivy image "$IMAGE_URI"
```

Scan only High and Critical findings:

```bash
trivy image --severity HIGH,CRITICAL "$IMAGE_URI"
```

## 6. Generate JSON Report

```bash
mkdir -p reports/lesson-12

trivy image \
  --scanners vuln \
  --format json \
  --output reports/lesson-12/trivy-image-report.json \
  "$IMAGE_URI"
```

## 7. Generate CycloneDX SBOM

```bash
trivy image \
  --format cyclonedx \
  --output reports/lesson-12/trivy-image-sbom.cdx.json \
  "$IMAGE_URI"
```

## 8. Enforce Security Gate

```bash
trivy image \
  --scanners vuln \
  --severity HIGH,CRITICAL \
  --exit-code 1 \
  "$IMAGE_URI"
```

Exit code 0 means the configured gate passed. Exit code 1 means matching findings were detected.

## 9. Reusable Scan Script

The reusable script is:

`scripts/security/scan-image.sh`

Run:

```bash
chmod +x scripts/security/scan-image.sh
./scripts/security/scan-image.sh
```

The script generates a vulnerability JSON report and CycloneDX SBOM, then evaluates the High/Critical security gate.

## 10. Remediation Process

1. Review the vulnerability identifier and affected package.
2. Check the installed and fixed versions.
3. Update the relevant dependency or base image.
4. Test the Flask application.
5. Build a new Docker image.
6. Push it using a new immutable ECR tag.
7. Scan the new image again.
8. Verify the security gate result.

## 11. Security Concepts Learned

- Container image vulnerability scanning
- CVE identifiers
- Vulnerability severity levels
- Trivy vulnerability database
- JSON security reports
- CycloneDX Software Bill of Materials
- High/Critical vulnerability security gate
- Container image remediation

## Completion Evidence

Record the following after practical execution:

- Trivy version:
- ECR image scanned:
- Image digest:
- Total vulnerability findings:
- Critical findings:
- High findings:
- Medium findings:
- Low findings:
- JSON report generated: Yes/No
- CycloneDX SBOM generated: Yes/No
- Security gate result: Pass/Fail
- Remediation performed, if applicable:

## Result

Trivy was used to scan the Flask container image stored in Amazon ECR. Vulnerability findings were reviewed, security reports were generated, and a High/Critical vulnerability gate was configured.

