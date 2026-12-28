# Lesson 9 – AWS CodeBuild Integration with GitHub and SonarQube

## 1. Lesson Objective

The objective of this lesson is to configure AWS CodeBuild to automatically build, test, analyse, and package the Flask application stored in GitHub.

CodeBuild will perform the following activities:

1. Download application source code from GitHub.
2. Install Python dependencies.
3. Execute automated tests using Pytest.
4. Generate the Python coverage report.
5. Connect to the private SonarQube server.
6. Perform static code analysis.
7. Wait for the SonarQube Quality Gate result.
8. Fail the build if the Quality Gate fails.
9. Package the application into `application.zip`.
10. Generate `coverage.xml`.
11. Upload the output artifact to Amazon S3.

### Expected architecture

GitHub → AWS CodeBuild → Pytest → Coverage Report → SonarQube → Quality Gate → Application Packaging → Amazon S3

This lesson creates the build stage. AWS CodePipeline integration and automated EC2 deployment will be configured in Lesson 10.

---

## 2. Project Environment Details

| Configuration | Value |
|---|---|
| AWS Region | ap-south-1 |
| AWS Account ID | 559148370687 |
| GitHub Repository | AWS-CICD-DevSecOps-Project-Demo |
| GitHub Branch | main |
| Workstation EC2 Private IP | 10.20.1.199 |
| SonarQube Port | 9000 |
| SonarQube URL | http://10.20.1.199:9000 |
| SonarQube Project | AWS DevSecOps Demo |
| SonarQube Project Key | aws-devsecops-demo |
| CodeBuild Project | devsecops-ec2-build |
| CodeBuild IAM Role | devsecops-codebuild-ec2-role |
| CodeBuild Security Group | devsecops-codebuild-sg |
| Artifact Bucket | aws-devsecops-artifacts-559148370687-ap-south-1 |
| Secrets Manager Secret | devsecops/sonarqube |

### Existing infrastructure

The project already has:

- Workstation EC2 with SonarQube and PostgreSQL running through Docker Compose.
- Deployment EC2 with Nginx and CodeDeploy agent.
- GitHub application repository.
- S3 artifact bucket.
- IAM roles created in Lesson 3.
- SonarQube project and analysis token.
- Flask application and automated tests.

---

# PART A – NETWORK CONFIGURATION

## 3. Understand Why CodeBuild Needs VPC Access

SonarQube is installed on the workstation EC2 instance.

Its private IP address is:

`10.20.1.199`

SonarQube is accessible through:

`http://10.20.1.199:9000`

CodeBuild normally runs in an AWS-managed build environment. To access a private EC2 instance, the build environment must be connected to the project VPC.

Therefore, VPC access must be enabled in the CodeBuild project.

### Communication requirements

| Destination | Purpose |
|---|---|
| Workstation EC2 | Access SonarQube |
| PyPI | Download Python dependencies |
| SonarSource | Download SonarScanner |
| Secrets Manager | Retrieve SonarQube token |
| CloudWatch Logs | Publish build logs |
| Amazon S3 | Upload build artifacts |

VPC access does not automatically provide internet connectivity.

Because this project does not currently have a NAT Gateway, an appropriate internet egress solution must be configured before running a build that downloads packages or SonarScanner.

## 4. Create CodeBuild Security Group

Open:

AWS Console → EC2 → Network & Security → Security Groups.

Click Create Security Group.

Configure:

| Setting | Value |
|---|---|
| Name | devsecops-codebuild-sg |
| Description | Security group for DevSecOps CodeBuild |
| VPC | Existing project VPC |

### Inbound rules

Do not add inbound rules.

CodeBuild initiates outbound connections and does not require unsolicited inbound connections.

### Outbound rules

For the initial implementation:

| Type | Protocol | Port | Destination |
|---|---|---|---|
| All traffic | All | All | 0.0.0.0/0 |

This permissive outbound configuration is for initial troubleshooting and learning. It can be restricted after the pipeline is working.

Create the security group and record its security group ID.

## 5. Allow CodeBuild to Access SonarQube

Open:

EC2 → Security Groups.

Select the security group attached to the workstation EC2.

Choose Edit inbound rules.

Add:

| Setting | Value |
|---|---|
| Type | Custom TCP |
| Protocol | TCP |
| Port | 9000 |
| Source | devsecops-codebuild-sg |

Select the CodeBuild security group as the source.

Save the rule.

This permits CodeBuild network interfaces associated with that security group to access SonarQube.

Do not expose SonarQube port 9000 to 0.0.0.0/0.

## 6. Verify VPC and Subnets

Open:

AWS Console → VPC → Your VPCs.

Identify the VPC containing workstation EC2 private IP `10.20.1.199`.

Record:

- VPC ID
- VPC CIDR
- Subnet ID
- Availability Zone

Open:

VPC → Subnets.

Identify:

1. Existing public subnet.
2. Existing private subnet intended for CodeBuild.

A public subnet normally has a default route to an Internet Gateway.

A private subnet normally has a local VPC route and may have a default route to a NAT Gateway.

Do not create another VPC if the existing project VPC is suitable.

## 7. Configure NAT Gateway for Internet Egress

### Why NAT Gateway is required

CodeBuild must download packages and the SonarScanner distribution from external servers.

A CodeBuild network interface placed in a private subnet cannot automatically access the internet.

A public subnet alone does not solve this because CodeBuild's VPC network interface does not automatically receive a public IP address.

A NAT Gateway is one way to provide internet access to private subnet resources.

### Important cost warning

NAT Gateway incurs hourly and data processing charges. It is not automatically free under the AWS Free Tier.

For this learning project, it can be created temporarily for testing and deleted afterward.

### Step 1 – Allocate Elastic IP

Open:

EC2 → Network & Security → Elastic IPs.

Click Allocate Elastic IP address.

Allocate an Elastic IP in the Mumbai region.

Record the allocation ID.

### Step 2 – Create NAT Gateway

Open:

VPC → NAT Gateways → Create NAT Gateway.

Configure:

| Setting | Value |
|---|---|
| Name | devsecops-temporary-nat |
| Subnet | Existing public subnet |
| Connectivity type | Public |
| Elastic IP | Newly allocated Elastic IP |

Click Create NAT Gateway.

Wait until its status is Available.

### Step 3 – Verify Public Subnet Route Table

The public subnet route table should contain:

| Destination | Target |
|---|---|
| Actual VPC CIDR | local |
| 0.0.0.0/0 | Internet Gateway |

The Internet Gateway must be attached to the project VPC.

### Step 4 – Update Private Subnet Route Table

Open:

VPC → Route Tables.

Select the route table associated with the CodeBuild private subnet.

Choose Edit routes.

Add:

| Destination | Target |
|---|---|
| 0.0.0.0/0 | Newly created NAT Gateway |

IMPORTANT: Retain the existing local VPC route.

Example:

| Destination | Target |
|---|---|
| 10.20.0.0/16 | local |
| 0.0.0.0/0 | nat-xxxxxxxx |

The VPC CIDR shown is illustrative. Use the actual CIDR of your VPC.

The local route allows CodeBuild to communicate with workstation EC2.

The NAT route allows internet communication.

### Alternative to NAT Gateway

A more advanced private-build architecture can use:

- A prebuilt CodeBuild custom image containing Python dependencies and SonarScanner.
- Amazon ECR.
- S3, ECR, CloudWatch Logs and Secrets Manager VPC endpoints.
- Private package repositories or internal dependency mirrors.

This avoids relying on general internet access during the build but requires additional configuration. It is not necessary for the initial learning implementation.

---

# PART B – SONARQUBE CONFIGURATION

## 8. Verify SonarQube on Workstation EC2

SSH into workstation EC2.

Navigate to the SonarQube directory:

```bash
cd ~/sonarqube
```

Check Docker containers:

```bash
docker compose ps
```

Both SonarQube and PostgreSQL should be running.

Check SonarQube:

```bash
curl -s http://localhost:9000/api/system/status
```

Expected:

```json
{
  "status": "UP"
}
```

Check the workstation private IP:

```bash
hostname -I
```

Confirm that it includes:

`10.20.1.199`

## 9. Generate SonarQube Token

Open:

SonarQube → Profile Icon → My Account → Security.

Generate a token.

Suggested name:

`aws-devsecops-codebuild`

Choose a project analysis token if supported by your SonarQube version.

Select:

`AWS DevSecOps Demo`

Generate and copy the token.

Do not put the token in:

- GitHub source code.
- sonar-project.properties.
- buildspec.yml.
- README.md.
- Public documentation.

The token will be stored in AWS Secrets Manager.

---

# PART C – AWS SECRETS MANAGER

## 10. Store SonarQube Token in Secrets Manager

Open:

AWS Console → Secrets Manager.

Click Store a new secret.

Choose:

Other type of secret.

Enter the secret as JSON:

```json
{
  "SONAR_TOKEN": "YOUR_ACTUAL_SONARQUBE_TOKEN"
}
```

Replace the placeholder with your actual token.

Do not use the example text as the real token.

Configure:

| Setting | Value |
|---|---|
| Secret name | devsecops/sonarqube |
| Description | SonarQube analysis token for CodeBuild |
| Encryption | Default AWS managed encryption key |

Complete the secret creation.

Record the secret ARN.

The ARN includes a generated suffix, so retrieve the actual ARN from the Secrets Manager console.

CodeBuild will retrieve this secret during the build.

---

# PART D – IAM CONFIGURATION

## 11. Configure CodeBuild IAM Role

Open:

AWS Console → IAM → Roles.

Select:

`devsecops-codebuild-ec2-role`

The trust relationship should allow AWS CodeBuild:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "codebuild.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
```

This allows the CodeBuild service to assume the role.

## 12. CloudWatch Logs Policy

Create an inline policy:

Name:

`DevSecOpsCodeBuildCloudWatchLogsPolicy`

Policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "*"
    }
  ]
}
```

Purpose:

Allows CodeBuild to create log groups and publish build logs to CloudWatch.

## 13. Secrets Manager Policy

Create:

`DevSecOpsCodeBuildSecretsPolicy`

Policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "secretsmanager:GetSecretValue"
      ],
      "Resource": "YOUR_ACTUAL_SECRET_ARN"
    }
  ]
}
```

Replace `YOUR_ACTUAL_SECRET_ARN` with the ARN of `devsecops/sonarqube`.

Purpose:

Allows CodeBuild to retrieve the SonarQube token.

If you use a customer-managed KMS key instead of the default AWS managed key, the role may also require the appropriate KMS decrypt permission.

## 14. S3 Artifact Upload Policy

Create:

`DevSecOpsCodeBuildS3ArtifactPolicy`

Policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetBucketLocation",
        "s3:ListBucket",
        "s3:GetBucketAcl"
      ],
      "Resource": "arn:aws:s3:::aws-devsecops-artifacts-559148370687-ap-south-1"
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl",
        "s3:AbortMultipartUpload"
      ],
      "Resource": "arn:aws:s3:::aws-devsecops-artifacts-559148370687-ap-south-1/*"
    }
  ]
}
```

Purpose:

Allows CodeBuild to upload artifacts to the existing S3 bucket.

The exact required permissions depend on the artifact configuration and bucket policy. Keep permissions scoped to the project bucket.

## 15. VPC Access Policy

Create:

`DevSecOpsCodeBuildVPCAccessPolicy`

A typical starting policy for CodeBuild VPC network-interface management is:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:CreateNetworkInterface",
        "ec2:DescribeDhcpOptions",
        "ec2:DescribeNetworkInterfaces",
        "ec2:DeleteNetworkInterface",
        "ec2:DescribeSubnets",
        "ec2:DescribeSecurityGroups",
        "ec2:DescribeVpcs"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:CreateNetworkInterfacePermission"
      ],
      "Resource": "arn:aws:ec2:ap-south-1:559148370687:network-interface/*",
      "Condition": {
        "StringEquals": {
          "ec2:AuthorizedService": "codebuild.amazonaws.com"
        }
      }
    }
  ]
}
```

Purpose:

Allows CodeBuild to create and manage the network interfaces required to connect to the selected VPC subnets.

Follow AWS's current CodeBuild VPC service-role policy requirements if the service reports additional permissions or resource restrictions.

---

# PART E – GITHUB PROJECT CONFIGURATION

## 16. Verify Repository Structure

Your GitHub repository should contain:

```text
AWS-CICD-DevSecOps-Project-Demo/
│
├── app/
│   ├── __init__.py
│   └── routes.py
│
├── tests/
│   └── test_app.py
│
├── scripts/
│   ├── application_stop.sh
│   ├── before_install.sh
│   ├── after_install.sh
│   ├── application_start.sh
│   └── validate_service.sh
│
├── sonar-project.properties
├── requirements.txt
├── requirements-dev.txt
├── appspec.yml
├── buildspec.yml
├── .gitignore
└── README.md
```

## 17. Verify requirements.txt

File:

`requirements.txt`

```text
Flask==3.1.2
gunicorn==23.0.0
```

These are the application runtime dependencies.

## 18. Verify requirements-dev.txt

File:

`requirements-dev.txt`

```text
-r requirements.txt
pytest==8.4.2
pytest-cov==6.2.1
```

These are the development and testing dependencies.

`pytest` runs automated tests.

`pytest-cov` generates the Python coverage report.

## 19. Verify sonar-project.properties

File:

`sonar-project.properties`

```properties
sonar.projectKey=aws-devsecops-demo
sonar.projectName=AWS DevSecOps Demo
sonar.projectVersion=1.0

sonar.sources=app
sonar.tests=tests
sonar.test.inclusions=tests/**/*.py

sonar.python.version=3.9

sonar.python.coverage.reportPaths=coverage.xml

sonar.sourceEncoding=UTF-8
```

Explanation:

| Property | Purpose |
|---|---|
| sonar.projectKey | Unique SonarQube project identifier |
| sonar.projectName | Project display name |
| sonar.sources | Application source folder |
| sonar.tests | Automated test folder |
| sonar.test.inclusions | Identifies test files |
| sonar.python.version | Python syntax version |
| sonar.python.coverage.reportPaths | Coverage report location |
| sonar.sourceEncoding | Source file encoding |

Do not store the SonarQube token in this file.

---

# PART F – CREATE BUILDSPEC.YML

## 20. Understand buildspec.yml

The buildspec file tells AWS CodeBuild what commands to execute and in which order.

It contains these phases:

1. Install
2. Pre-build
3. Build
4. Post-build
5. Artifacts

File:

`buildspec.yml`

Use the following as the project build configuration:

```yaml
version: 0.2

env:
  secrets-manager:
    SONAR_TOKEN: "devsecops/sonarqube:SONAR_TOKEN"

  variables:
    SONAR_HOST_URL: "http://10.20.1.199:9000"

phases:

  install:
    runtime-versions:
      python: 3.11

    commands:
      - echo "Installing Python dependencies"
      - python --version
      - pip --version
      - pip install --upgrade pip
      - pip install -r requirements-dev.txt

      - echo "Downloading SonarScanner"

      - curl -fL -o sonar-scanner.zip https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-8.5.0.16571-linux-x64.zip

      - unzip -q sonar-scanner.zip

  pre_build:
    commands:
      - echo "Starting pre-build checks"

      - python --version

      - python -m pytest --version

      - test -n "$SONAR_TOKEN"

      - test -f sonar-project.properties

      - echo "Checking SonarQube availability"

      - curl -fsS "$SONAR_HOST_URL/api/system/status"

  build:
    commands:
      - echo "Running automated tests"

      - python -m pytest -v --cov=app --cov-report=term-missing --cov-report=xml:coverage.xml

      - echo "Verifying coverage report"

      - test -f coverage.xml

      - echo "Running SonarQube analysis"

      - ./sonar-scanner-8.5.0.16571-linux-x64/bin/sonar-scanner -Dsonar.host.url="$SONAR_HOST_URL" -Dsonar.qualitygate.wait=true -Dsonar.qualitygate.timeout=300

  post_build:
    commands:
      - echo "Preparing deployment artifact"

      - zip -r application.zip app scripts appspec.yml requirements.txt

      - echo "Application package created"

      - ls -lh application.zip coverage.xml

artifacts:
  files:
    - application.zip
    - coverage.xml

  discard-paths: yes
```

### Important buildspec notes

- The scanner version and download URL must be verified against the official SonarSource distribution. If the URL is unavailable, select a compatible published CLI version and update both the download URL and executable path.
- The CodeBuild image must support Python 3.11 and provide `curl`, `unzip` and `zip`.
- The SonarQube token is retrieved from Secrets Manager.
- The buildspec does not contain any password or token.
- Pytest must execute before SonarScanner.
- Coverage must be generated before SonarScanner.
- The scanner waits for the Quality Gate result.
- The application ZIP includes the files required for Lesson 8 deployment.
- `coverage.xml` is uploaded as a separate output artifact.

The project output configuration in CodeBuild must also be set to Amazon S3. The buildspec defines the files; the project configuration defines where CodeBuild stores them.

### Important: Do not suppress scanner errors

Never use:

```bash
sonar-scanner || true
```

This hides the scanner's non-zero exit status and can allow an unsuccessful Quality Gate check to appear successful.

---

# PART G – CREATE CODEBUILD PROJECT

## 21. Open AWS CodeBuild

Navigate:

AWS Console → Developer Tools → CodeBuild.

Click Build projects.

Choose Create build project.

Configure the project.

### Project configuration

| Setting | Value |
|---|---|
| Project name | devsecops-ec2-build |
| Description | AWS DevSecOps Flask application build and SonarQube analysis |

### Source configuration

| Setting | Value |
|---|---|
| Source provider | GitHub |
| Repository | AWS-CICD-DevSecOps-Project-Demo |
| Branch | main |
| Buildspec | Use a buildspec file |
| Buildspec name | buildspec.yml |

Authorize the GitHub connection if required.

Use a supported GitHub connection or OAuth configuration.

### Environment configuration

| Setting | Value |
|---|---|
| Provisioning model | On-demand |
| Environment image | Managed image |
| Compute | EC2 |
| Operating system | Linux |
| Runtime | Standard |
| Image | A supported CodeBuild standard image with Python 3.11 |
| Privileged mode | Disabled |
| Service role | devsecops-codebuild-ec2-role |

Privileged mode is not needed for this lesson because we are not building Docker images yet.

Docker image building will be addressed in Lesson 11.

### Timeout

Configure a suitable timeout, for example:

`30 minutes`

### VPC configuration

Expand Additional configuration → VPC.

Configure:

| Setting | Value |
|---|---|
| VPC | Existing project VPC |
| Subnets | Selected private subnet or subnets |
| Security groups | devsecops-codebuild-sg |

Select the private subnet with the configured internet egress route.

### Artifacts configuration

Choose:

| Setting | Value |
|---|---|
| Type | Amazon S3 |
| Bucket | aws-devsecops-artifacts-559148370687-ap-south-1 |
| Packaging | ZIP |
| Artifact name | codebuild-output |

Use the same artifact bucket already created in Lesson 8.

Do not configure the project to use a different bucket unintentionally.

### Logs configuration

Enable CloudWatch Logs.

Suggested log group:

`/aws/codebuild/devsecops-ec2-build`

Suggested stream name:

`build-log`

Create the project.

---

# PART H – RUN FIRST CODEBUILD BUILD

## 22. Start the Build

Open:

AWS Console → CodeBuild → Build projects.

Select:

`devsecops-ec2-build`

Click Start build.

Wait for the build to complete.

## 23. Understand CodeBuild Phases

| Phase | Purpose |
|---|---|
| SUBMITTED | Build request received |
| QUEUED | Build waits for resources |
| PROVISIONING | AWS prepares build environment |
| DOWNLOAD_SOURCE | GitHub source is downloaded |
| INSTALL | Python dependencies and SonarScanner installed |
| PRE_BUILD | Checks and environment validation |
| BUILD | Pytest, coverage and SonarQube analysis |
| POST_BUILD | Application ZIP packaging |
| UPLOAD_ARTIFACTS | CodeBuild uploads configured artifacts |
| FINALIZING | Build completion |

A successful build should show an overall status of SUCCEEDED.

## 24. Verify Test Execution

Open the CodeBuild logs.

Find:

```text
Running automated tests
```

The Pytest result should show all tests passing.

Example:

```text
======================== test session starts ========================

tests/test_app.py ... PASSED

======================== 2 passed ========================
```

The exact number of tests depends on the repository.

## 25. Verify Coverage Report

The build must generate:

`coverage.xml`

The coverage report is used by SonarQube to calculate Python test coverage.

Check the build logs for the coverage report generation command and its result.

## 26. Verify SonarQube Analysis

Open:

`http://10.20.1.199:9000`

Navigate:

Projects → AWS DevSecOps Demo.

Verify that the latest analysis is visible.

Check:

- Bugs
- Vulnerabilities
- Code smells
- Security hotspots
- Coverage
- Quality Gate

## 27. Verify S3 Artifacts

Open:

AWS Console → S3.

Select:

`aws-devsecops-artifacts-559148370687-ap-south-1`

Find the configured CodeBuild output object.

For this project, the output object observed during testing was:

`codebuild-output.zip`

Download the object and inspect its contents:

```bash
unzip -l codebuild-output.zip
```

Expected:

```text
application.zip
coverage.xml
```

The output ZIP is the CodeBuild artifact. The inner `application.zip` is the package intended for application deployment.

This verifies:

1. Application package generated.
2. Coverage report generated.
3. Both files included in the output artifact.
4. S3 upload completed.

---

# PART I – QUALITY GATE FAILURE TEST

## 28. Understand the Quality Gate Failure Scenario

A Quality Gate decides whether the analysed code meets the project's quality requirements.

For this project, the intended behavior is:

- Tests pass.
- SonarQube analysis is submitted.
- Quality Gate is evaluated.
- CodeBuild fails if the Quality Gate fails.

An analysis can be successfully submitted even when its Quality Gate fails.

This is why the scanner must wait for the Quality Gate result.

## 29. Verify Quality Gate Enforcement

Check the scanner command in `buildspec.yml`.

It must contain:

```bash
-Dsonar.qualitygate.wait=true
-Dsonar.qualitygate.timeout=300
```

Do not use `|| true` or other commands that hide the scanner failure.

## 30. Temporarily Change Coverage Threshold

Open SonarQube.

Navigate:

Quality Gates → Your project's assigned Quality Gate → Conditions.

Record the existing Quality Gate conditions.

Temporarily configure:

| Setting | Value |
|---|---|
| Metric | Coverage |
| Scope | New Code |
| Operator | Is less than |
| Threshold | 100 |

This condition should fail if the New Code coverage is below 100%.

Do not use 101 because SonarQube restricts this coverage threshold to 0–100.

Save the condition.

Confirm that the modified Quality Gate is actually assigned to AWS DevSecOps Demo.

## 31. Introduce Untested New Code

Open:

`app/routes.py`

Add a new endpoint without adding a corresponding automated test:

```python
@main.route("/about", methods=["GET"])
def about():
    app_info = {
        "application": "AWS DevSecOps Demo",
        "purpose": "Quality Gate failure testing",
        "version": "1.0"
    }

    return jsonify(app_info), 200
```

Keep the existing `/` and `/health` endpoints unchanged.

Do not add a test for `/about` during this controlled experiment.

This introduces new executable application code that should remain uncovered.

### Important New Code considerations

SonarQube evaluates coverage on New Code relative to the configured New Code definition.

A code change will not necessarily be treated as New Code under every project configuration.

Check the New Code definition and latest analysis baseline.

Also ensure the `coverage.xml` report is imported successfully. If coverage is missing or not imported, the result may not reflect the intended experiment.

## 32. Push the Change to GitHub

Commit the source code:

```bash
git add app/routes.py

git commit -m "Add untested endpoint for Quality Gate failure test"

git push origin main
```

Verify that GitHub shows the latest commit.

## 33. Run CodeBuild Again

Open:

AWS Console → CodeBuild → Build projects.

Select:

`devsecops-ec2-build`

Click Start build.

Wait for the analysis and Quality Gate evaluation.

### Expected results

| Activity | Expected result |
|---|---|
| GitHub source download | Success |
| Python dependency installation | Success |
| Pytest | Passed |
| Coverage report | Generated |
| SonarQube analysis | Submitted |
| New Code coverage condition | Failed if actual coverage is below 100% |
| SonarScanner exit status | Non-zero if Quality Gate fails |
| Overall CodeBuild | FAILED |

### Verify in SonarQube

Open:

Projects → AWS DevSecOps Demo.

Check:

- Latest analysis date.
- New Code coverage.
- Quality Gate status.
- Failed condition details.

### Verify in CodeBuild

Open the build logs.

Find the SonarScanner execution.

Confirm that the scanner reported the failed Quality Gate and returned a non-zero status.

The overall CodeBuild result should be FAILED.

### Important artifact behavior

CodeBuild may still attempt the UPLOAD_ARTIFACTS phase after a failed build, depending on the build configuration and phase execution.

Therefore, an artifact existing in S3 does not prove that the Quality Gate passed.

The overall CodeBuild result and the SonarQube Quality Gate status are the important verification points.

## 34. Troubleshooting if the Build Succeeds Unexpectedly

If CodeBuild succeeds even though you expected the Quality Gate to fail, check:

1. Is the correct Quality Gate assigned to AWS DevSecOps Demo?
2. Did the temporary coverage condition save successfully?
3. Is the condition on New Code or Overall Code?
4. Is the New Code definition configured as expected?
5. Does SonarQube show the new endpoint as New Code?
6. Was `coverage.xml` generated?
7. Was the coverage report imported into SonarQube?
8. Does the scanner command include `sonar.qualitygate.wait=true`?
9. Does the buildspec contain `|| true` or error suppression?
10. Does the CodeBuild log show the latest GitHub commit?

Do not assume that adding an untested endpoint alone guarantees a failed build. Verify the actual New Code coverage metric and failed Quality Gate condition.

---

# PART J – RESTORE QUALITY GATE AND VERIFY SUCCESS

## 35. Restore Original Quality Gate

After the failure test:

1. Open SonarQube.
2. Navigate to Quality Gates.
3. Select the modified Quality Gate.
4. Restore the original coverage threshold.
5. Remove any temporary condition if it was added only for testing.
6. Save the changes.
7. Verify the project assignment.

Do not leave the temporary testing condition active.

## 36. Add Test for the New Endpoint

Open:

`tests/test_app.py`

Add a test for `/about`:

```python
def test_about_endpoint(client):
    response = client.get("/about")

    assert response.status_code == 200

    data = response.get_json()

    assert data["application"] == "AWS DevSecOps Demo"
    assert data["version"] == "1.0"
```

If your existing test file uses a fixture or creates the Flask test client differently, adapt the test to that existing structure.

Run tests locally:

```bash
python -m pytest -v --cov=app --cov-report=term-missing --cov-report=xml:coverage.xml
```

Confirm that all tests pass.

Check that coverage has improved.

## 37. Push the Updated Code

```bash
git add app/routes.py tests/test_app.py

git commit -m "Add tests for about endpoint"

git push origin main
```

## 38. Run Final CodeBuild Build

Open:

AWS Console → CodeBuild → Build projects.

Select:

`devsecops-ec2-build`

Click Start build.

Expected:

| Activity | Expected result |
|---|---|
| Source download | Success |
| Pytest | Passed |
| Coverage report | Generated |
| SonarQube analysis | Success |
| Quality Gate | Passed |
| Application package | Generated |
| S3 artifact upload | Success |
| Overall build | SUCCEEDED |

Verify the latest analysis in SonarQube and the output artifact in S3.

---

# PART K – TROUBLESHOOTING

## 39. AccessDenied when retrieving SonarQube token

Cause:

CodeBuild IAM role does not have permission to read the secret.

Solution:

Verify:

- Secret name is correct.
- Secret ARN is correct.
- CodeBuild service role has `secretsmanager:GetSecretValue`.
- The secret JSON key is `SONAR_TOKEN`.

## 40. SonarQube Connection Timeout

Cause:

CodeBuild cannot reach the private workstation EC2.

Check:

- CodeBuild VPC is correct.
- Private subnet is correct.
- CodeBuild security group is attached.
- Workstation security group allows TCP 9000 from CodeBuild SG.
- Local route exists.
- Network ACLs permit the communication.
- SonarQube is running.

## 41. Unable to Download Python Dependencies

Cause:

CodeBuild has no internet egress.

Check:

- NAT Gateway status.
- Private route table.
- NAT Gateway public subnet.
- Internet Gateway attachment.
- Security group outbound rules.
- Network ACL rules.

## 42. SonarQube HTTP 401 Unauthorized

Cause:

SonarQube token is invalid, expired or incorrectly retrieved.

Solution:

- Generate a new project analysis token.
- Update the Secrets Manager secret.
- Confirm the JSON key is `SONAR_TOKEN`.
- Run the build again.

Never print the token in the CodeBuild logs.

## 43. Coverage Report Not Imported

Cause:

SonarQube cannot locate or parse `coverage.xml`.

Check:

- Pytest coverage command.
- Coverage file exists.
- `sonar.python.coverage.reportPaths=coverage.xml`.
- File is generated before SonarScanner executes.
- Report paths correspond to the checked-out project.

## 44. Quality Gate Fails but CodeBuild Succeeds

Check:

- `sonar.qualitygate.wait=true` is present.
- Scanner exit status is not suppressed.
- The project uses the intended Quality Gate.
- The buildspec does not use `|| true`.
- No command is masking the scanner's non-zero exit status.

## 45. Build Fails During Artifact Upload

Check:

- S3 bucket name.
- Bucket region.
- CodeBuild IAM role.
- S3 artifact upload permissions.
- Bucket policy.
- Object ownership and encryption settings.

---

# PART L – CLEANUP AND COST CONTROL

## 46. Remove Temporary NAT Gateway

After completing the required builds:

1. Open VPC → Route Tables.
2. Select the CodeBuild private subnet route table.
3. Remove the temporary `0.0.0.0/0` route to the NAT Gateway.
4. Retain the local VPC route.
5. Save the route table.
6. Open VPC → NAT Gateways.
7. Select `devsecops-temporary-nat`.
8. Delete the NAT Gateway.
9. Wait until it is deleted.
10. Open EC2 → Elastic IPs.
11. Release the Elastic IP if it is no longer required.

Do not delete the Internet Gateway or project VPC.

Remember: future CodeBuild runs using the same build configuration will need a working internet egress path for external downloads.

## 47. Other Cost Considerations

Check:

- NAT Gateway hourly and data processing charges.
- Elastic IP charges.
- EC2 compute charges.
- EBS storage charges.
- S3 storage and requests.
- CloudWatch Logs storage.

Do not assume that all these resources are free because the account uses Free Tier.

---

# PART M – LESSON 9 COMPLETION CHECKLIST

- [ ] Verified project VPC and subnet configuration.
- [ ] Created `devsecops-codebuild-sg`.
- [ ] Allowed CodeBuild SG to access workstation TCP port 9000.
- [ ] Verified SonarQube status.
- [ ] Configured internet egress for CodeBuild.
- [ ] Configured Secrets Manager token.
- [ ] Configured CodeBuild IAM role.
- [ ] Added CloudWatch Logs permissions.
- [ ] Added Secrets Manager permissions.
- [ ] Added S3 artifact permissions.
- [ ] Added VPC network-interface permissions.
- [ ] Verified GitHub repository structure.
- [ ] Created `buildspec.yml`.
- [ ] Configured CodeBuild project.
- [ ] Configured CodeBuild VPC settings.
- [ ] Configured S3 output artifacts.
- [ ] Executed first CodeBuild build.
- [ ] Verified Pytest execution.
- [ ] Verified `coverage.xml`.
- [ ] Verified SonarQube analysis.
- [ ] Verified Quality Gate passed.
- [ ] Verified `application.zip`.
- [ ] Verified S3 artifact upload.
- [ ] Tested a controlled Quality Gate failure.
- [ ] Verified CodeBuild failed on Quality Gate failure.
- [ ] Restored original Quality Gate.
- [ ] Added test coverage for temporary endpoint.
- [ ] Executed final successful build.
- [ ] Removed temporary NAT Gateway if created.
- [ ] Uploaded Lesson 9 documentation to GitHub.

---

# PART N – GITHUB DOCUMENTATION COMMIT

Save this documentation as:

`docs/lesson-09-codebuild-sonarqube.md`

From the project directory:

```bash
git add buildspec.yml docs/lesson-09-codebuild-sonarqube.md

git commit -m "Complete Lesson 9 CodeBuild and SonarQube integration"

git push origin main
```

Never commit:

- SonarQube token.
- Secrets Manager credentials.
- `.env` files.
- Python virtual environments.
- Temporary ZIP files.
- AWS access keys or secret keys.

---

# LESSON 9 FINAL OUTCOME

At the end of Lesson 9, the project should have an automated build process that:

1. Retrieves source code from GitHub.
2. Installs dependencies.
3. Executes automated tests.
4. Generates test coverage.
5. Runs SonarQube static analysis.
6. Enforces the SonarQube Quality Gate.
7. Fails the build when the Quality Gate fails.
8. Packages the application.
9. Uploads the build artifacts to Amazon S3.

**Lesson 10 will connect this CodeBuild project to AWS CodePipeline and CodeDeploy.**

The next pipeline will automate the complete EC2 deployment flow:

GitHub → CodeBuild → SonarQube Quality Gate → S3 Artifact → CodeDeploy → Deployment EC2.

