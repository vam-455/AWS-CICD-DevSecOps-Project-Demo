# Lesson 11 – Docker and Amazon ECR Integration

## 1. Lesson Overview

**Project:** AWS CI/CD DevSecOps Project  
**Lesson:** 11 – Docker and Amazon Elastic Container Registry (ECR)  
**AWS Region:** `ap-south-1` (Mumbai)  
**AWS Account ID:** `559148370687`  
**GitHub Repository:** `AWS-CICD-DevSecOps-Project-Demo`  
**ECR Repository:** `devsecops-flask-app`  
**Docker Image:** `devsecops-flask-app:lesson11-v1`

### Objective

The objective of this lesson is to containerize the existing Flask application using Docker, test the container locally, create a private Amazon ECR repository, and push the Docker image to ECR.

The image will be used in the upcoming lessons for Trivy security scanning and ECS deployment.

### Architecture

1. GitHub stores the Flask application source code.
2. Workstation EC2 retrieves the application source code.
3. Docker builds the application image.
4. The container is tested locally on the workstation EC2.
5. Amazon ECR stores the Docker image.
6. Lesson 12 uses Trivy to scan the image.
7. Lesson 13 uses the image for ECS deployment.

**Important:** This lesson prepares the container image for the separate ECS pipeline. It does not replace the existing EC2 CodeDeploy pipeline.

---

## 2. Infrastructure and Resource Details

| Resource | Configuration |
|---|---|
| AWS Region | ap-south-1 |
| AWS Account ID | 559148370687 |
| Workstation EC2 | Existing workstation instance |
| GitHub repository | AWS-CICD-DevSecOps-Project-Demo |
| Git branch | main |
| ECR repository | devsecops-flask-app |
| ECR visibility | Private |
| Image tag | lesson11-v1 |
| IAM role | devsecops-workstation-ec2-role |
| Docker application port | 8000 |
| Local test port | 8080 |

### NAT Gateway requirement

A NAT Gateway is not required when the workstation EC2 is in a public subnet, has a public IPv4 address, and has an Internet Gateway route.

Expected public-subnet route table:

| Destination | Target |
|---|---|
| VPC CIDR | local |
| 0.0.0.0/0 | Internet Gateway |

The workstation must have internet connectivity to download the Python base image and communicate with Amazon ECR.

Do not assume that a public subnet alone provides internet connectivity. Verify the public IPv4 address, route table, Internet Gateway attachment, and security group outbound rules.

For this project, the NAT Gateway is being removed to reduce costs. Do not recreate it unless a later lesson specifically requires it.

---

## 3. Connect to Workstation EC2

Connect to the workstation EC2 using SSH.

Navigate to the project directory:

```bash
cd /root/projects/AWS-CICD-DevSecOps-Project-Demo
```

Verify the current directory:

```bash
pwd
```

Check the project files:

```bash
ls -la
```

Check Git status:

```bash
git status
```

Check the current branch:

```bash
git branch
```

Retrieve the latest committed changes:

```bash
git pull --ff-only origin main
```

Run the pull command only after confirming that local changes are committed or safely preserved.

---

## 4. Verify Existing Application Files

Check the Flask application:

```bash
cat app/__init__.py
```

Expected configuration:

```python
from flask import Flask

def create_app():
    app = Flask(__name__)
    from app.routes import main
    app.register_blueprint(main)
    return app
```

Check application routes:

```bash
cat app/routes.py
```

The application should contain the existing home and health endpoints.

Check application dependencies:

```bash
cat requirements.txt
```

Expected dependencies:

```text
Flask==3.1.2
gunicorn==23.0.0
```

The Docker image uses `requirements.txt` to install the application runtime dependencies.

---

## 5. Verify Docker Installation

Check Docker version:

```bash
docker --version
```

Check Docker service:

```bash
sudo systemctl status docker
```

Check Docker engine information:

```bash
sudo docker info
```

If Docker is not installed on Amazon Linux 2023, install it:

```bash
sudo dnf install docker -y
```

Enable Docker:

```bash
sudo systemctl enable docker
```

Start Docker:

```bash
sudo systemctl start docker
```

Verify again:

```bash
sudo docker --version
sudo systemctl status docker
sudo docker info
```

Check available disk space:

```bash
df -h
```

Docker needs sufficient free disk space to download the base image and build the application image.

---

## 6. Create the Dockerfile

Navigate to the project root:

```bash
cd /root/projects/AWS-CICD-DevSecOps-Project-Demo
```

Create the Dockerfile:

```bash
vi Dockerfile
```

Add the following configuration:

```dockerfile
# Use an official lightweight Python base image
FROM python:3.11-slim

# Prevent Python from creating unnecessary bytecode files
ENV PYTHONDONTWRITEBYTECODE=1

# Display Python logs immediately
ENV PYTHONUNBUFFERED=1

# Set the application working directory
WORKDIR /app

# Create a non-root user for security
RUN groupadd --system app && \
    useradd --system --gid app --home-dir /app app

# Copy dependency file first
COPY requirements.txt .

# Install application dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy Flask application source code
COPY --chown=app:app app/ ./app/

# Run the application as a non-root user
USER app

# Document the application port
EXPOSE 8000

# Container health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"]

# Start the application using Gunicorn
CMD ["gunicorn", "--workers", "2", "--bind", "0.0.0.0:8000", "app:create_app()"]
```

Save and exit.

### Dockerfile explanation

| Instruction | Purpose |
|---|---|
| FROM | Selects the base image |
| ENV | Defines environment variables |
| WORKDIR | Sets the container working directory |
| RUN | Executes commands during image creation |
| COPY | Copies application files into the image |
| USER | Runs the application as a non-root user |
| EXPOSE | Documents the container application port |
| HEALTHCHECK | Checks application availability |
| CMD | Defines the container startup command |

The application listens on `0.0.0.0:8000` inside the container so Docker can forward requests to it.

---

## 7. Create the .dockerignore File

Create the file:

```bash
vi .dockerignore
```

Add:

```text
.git
.gitignore
.github
__pycache__
*.pyc
*.pyo
*.pyd
.pytest_cache
.coverage
coverage.xml
.venv
venv
.env
.env.*
*.pem
*.key
*.log
tests/
docs/
```

Save and exit.

### Purpose of .dockerignore

The `.dockerignore` file prevents unnecessary files from being included in the Docker build context.

Examples:

- Git history
- Python cache files
- Test files
- Coverage reports
- Local virtual environments
- Environment files
- Private key files
- Documentation

This helps reduce the build context and avoids accidentally copying local secrets into the image.

Do not exclude `app/` or `requirements.txt`.

---

## 8. Verify Docker Configuration

Check both files:

```bash
ls -l Dockerfile .dockerignore
```

Check the application directory:

```bash
ls -l app/
```

Check dependencies:

```bash
cat requirements.txt
```

Verify the health endpoint exists:

```bash
grep -n "health" app/routes.py
```

The Docker health check uses:

```text
http://127.0.0.1:8000/health
```

The endpoint must return HTTP 200.

---

## 9. Build the Docker Image

Build the image from the project root:

```bash
sudo docker build --pull -t devsecops-flask-app:lesson11-v1 .
```

### Command explanation

| Option | Purpose |
|---|---|
| docker build | Builds a Docker image |
| --pull | Checks for an updated base image |
| -t | Assigns an image name and tag |
| devsecops-flask-app | Image name |
| lesson11-v1 | Image version tag |
| . | Uses the current directory as build context |

During the build, Docker:

1. Downloads the Python base image if necessary.
2. Creates the application working directory.
3. Creates the non-root user.
4. Installs Flask and Gunicorn.
5. Copies the application source code.
6. Configures the health check.
7. Defines the Gunicorn startup command.

Verify the image:

```bash
sudo docker images
```

Inspect the image:

```bash
sudo docker image inspect devsecops-flask-app:lesson11-v1
```

Check the configured user:

```bash
sudo docker image inspect \
  --format '{{.Config.User}}' \
  devsecops-flask-app:lesson11-v1
```

Expected output:

```text
app
```

This confirms that the image is configured to run as the non-root application user.

---

## 10. Run the Docker Container Locally

Run the image:

```bash
sudo docker run -d \
  --name devsecops-flask-test \
  -p 127.0.0.1:8080:8000 \
  devsecops-flask-app:lesson11-v1
```

### Port mapping explanation

```text
127.0.0.1:8080:8000
```

| Port | Meaning |
|---|---|
| 8080 | Workstation EC2 host port |
| 8000 | Container application port |

The host port is bound to localhost, so it does not need to be exposed through the EC2 security group.

Check the running container:

```bash
sudo docker ps
```

View container logs:

```bash
sudo docker logs devsecops-flask-test
```

Test the health endpoint:

```bash
curl -i http://127.0.0.1:8080/health
```

Test the home endpoint:

```bash
curl -i http://127.0.0.1:8080/
```

Check container health:

```bash
sudo docker inspect \
  --format '{{.State.Health.Status}}' \
  devsecops-flask-test
```

Expected output after the health check runs:

```text
healthy
```

### Stop and remove the local test container

```bash
sudo docker stop devsecops-flask-test
```

```bash
sudo docker rm devsecops-flask-test
```

The Docker image remains available locally.

---

## 11. Create a Private Amazon ECR Repository

Open AWS Console.

Navigate to:

**Amazon Elastic Container Registry → Private registry → Repositories → Create repository**

Select the following settings:

| Setting | Value |
|---|---|
| Visibility | Private |
| Repository name | devsecops-flask-app |
| Image tag mutability | Immutable |
| Encryption | AES-256 |
| Image scanning | Keep the available basic/default configuration |

Click **Create repository**.

### Why use a private repository?

The image contains our application and runtime dependencies. A private repository ensures that access is controlled through AWS IAM permissions.

### Why use immutable tags?

Immutable tags prevent an existing image tag from being overwritten accidentally.

For example, after pushing `lesson11-v1`, use a new version tag for a subsequent image build.

### Expected ECR repository URI

```text
559148370687.dkr.ecr.ap-south-1.amazonaws.com/devsecops-flask-app
```

Copy the actual repository URI from the AWS console and verify it against the account ID and region.

---

## 12. Configure IAM Permissions for ECR

The workstation EC2 uses the existing IAM instance role:

```text
devsecops-workstation-ec2-role
```

We need to provide ECR authentication and repository push/pull permissions.

### IAM console steps

1. Open AWS Console.
2. Navigate to IAM.
3. Select Roles.
4. Search for `devsecops-workstation-ec2-role`.
5. Open the role.
6. Select Add permissions.
7. Select Create inline policy.
8. Open the JSON editor.

Add the following policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ECRAuthentication",
      "Effect": "Allow",
      "Action": [
        "ecr:GetAuthorizationToken"
      ],
      "Resource": "*"
    },
    {
      "Sid": "ECRRepositoryPushPull",
      "Effect": "Allow",
      "Action": [
        "ecr:BatchCheckLayerAvailability",
        "ecr:CompleteLayerUpload",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:PutImage",
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
        "ecr:DescribeImages",
        "ecr:ListImages"
      ],
      "Resource": "arn:aws:ecr:ap-south-1:559148370687:repository/devsecops-flask-app"
    }
  ]
}
```

Policy name:

```text
DevSecOpsWorkstationECRPushPullPolicy
```

Create the policy and verify that it is attached to the workstation IAM role.

If equivalent permissions already exist, verify them rather than creating duplicate policies.

### Permission explanation

| Permission | Purpose |
|---|---|
| ecr:GetAuthorizationToken | Authenticates Docker with ECR |
| ecr:BatchCheckLayerAvailability | Checks existing image layers |
| ecr:InitiateLayerUpload | Starts image layer upload |
| ecr:UploadLayerPart | Uploads image layer data |
| ecr:CompleteLayerUpload | Completes the layer upload |
| ecr:PutImage | Registers the image in ECR |
| ecr:BatchGetImage | Retrieves image manifests |
| ecr:GetDownloadUrlForLayer | Downloads image layers |

---

## 13. Verify the Workstation IAM Role

Connect to the workstation EC2.

Run:

```bash
aws sts get-caller-identity
```

Verify the AWS account ID:

```text
559148370687
```

The returned ARN should identify the expected workstation IAM role.

Do not create permanent AWS access keys or store credentials inside the Dockerfile.

The workstation should obtain temporary credentials through its EC2 instance profile.

---

## 14. Configure ECR Environment Variables

Set the AWS region:

```bash
export AWS_REGION=ap-south-1
```

Set the AWS account ID:

```bash
export AWS_ACCOUNT_ID=559148370687
```

Set the repository name:

```bash
export ECR_REPOSITORY=devsecops-flask-app
```

Set the image tag:

```bash
export IMAGE_TAG=lesson11-v1
```

Create the ECR registry address:

```bash
export ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
```

Create the complete image URI:

```bash
export IMAGE_URI="${ECR_REGISTRY}/${ECR_REPOSITORY}:${IMAGE_TAG}"
```

Verify:

```bash
echo "$AWS_REGION"
echo "$AWS_ACCOUNT_ID"
echo "$ECR_REPOSITORY"
echo "$ECR_REGISTRY"
echo "$IMAGE_URI"
```

Expected image URI:

```text
559148370687.dkr.ecr.ap-south-1.amazonaws.com/devsecops-flask-app:lesson11-v1
```

These variables are shell environment variables and may need to be set again after reconnecting to the workstation.

---

## 15. Authenticate Docker with Amazon ECR

Run:

```bash
aws ecr get-login-password \
  --region "$AWS_REGION" \
| sudo docker login \
  --username AWS \
  --password-stdin "$ECR_REGISTRY"
```

Expected output:

```text
Login Succeeded
```

### Authentication explanation

1. AWS CLI requests an ECR authorization token.
2. AWS authenticates the workstation IAM role.
3. Docker receives the authentication token.
4. Docker can now communicate with the private ECR registry.

ECR authorization tokens are valid for 12 hours.

Do not store the ECR password in source code, Dockerfiles, or GitHub.

---

## 16. Tag the Docker Image for ECR

The local image currently has this name:

```text
devsecops-flask-app:lesson11-v1
```

Tag the image with the ECR registry URI:

```bash
sudo docker tag \
  devsecops-flask-app:lesson11-v1 \
  "$IMAGE_URI"
```

Verify:

```bash
sudo docker images
```

The image list should now show:

- `devsecops-flask-app:lesson11-v1`
- The ECR repository URI with tag `lesson11-v1`

Both names refer to the same image ID.

The tagging command does not rebuild the image. It assigns an additional name to the existing image.

---

## 17. Push the Docker Image to ECR

Run:

```bash
sudo docker push "$IMAGE_URI"
```

Docker uploads the image layers to the private ECR repository.

The push process:

1. Identifies the image layers.
2. Checks which layers already exist in ECR.
3. Uploads missing layers.
4. Registers the image manifest.
5. Stores the image under the specified tag.

The command should complete successfully and display the image digest.

---

## 18. Verify the Image in ECR

Open:

**AWS Console → ECR → Private repositories → devsecops-flask-app**

Verify:

| Field | Expected value |
|---|---|
| Repository | devsecops-flask-app |
| Image tag | lesson11-v1 |
| Image digest | SHA-256 digest |
| Image size | Actual uploaded size |
| Push timestamp | Recent timestamp |

### Verify through AWS CLI

```bash
aws ecr describe-images \
  --repository-name "$ECR_REPOSITORY" \
  --region "$AWS_REGION"
```

Display image tags, digest, and size:

```bash
aws ecr describe-images \
  --repository-name "$ECR_REPOSITORY" \
  --region "$AWS_REGION" \
  --query 'imageDetails[*].[imageTags,imageDigest,imageSizeInBytes]' \
  --output table
```

The output should contain the `lesson11-v1` tag.

---

## 19. Pull the Image from ECR

We have pushed the image to ECR. Now we verify that Docker can retrieve it.

Run:

```bash
sudo docker pull "$IMAGE_URI"
```

Verify:

```bash
sudo docker images
```

This confirms that the workstation can retrieve the image from the private ECR repository.

---

## 20. Run the ECR Image Locally

Run the image using its ECR URI:

```bash
sudo docker run -d \
  --name devsecops-ecr-test \
  -p 127.0.0.1:8080:8000 \
  "$IMAGE_URI"
```

Check the container:

```bash
sudo docker ps
```

Check logs:

```bash
sudo docker logs devsecops-ecr-test
```

Test the health endpoint:

```bash
curl -i http://127.0.0.1:8080/health
```

Test the home endpoint:

```bash
curl -i http://127.0.0.1:8080/
```

Check container health:

```bash
sudo docker inspect \
  --format '{{.State.Health.Status}}' \
  devsecops-ecr-test
```

Expected health status:

```text
healthy
```

### Stop and remove the test container

```bash
sudo docker stop devsecops-ecr-test
```

```bash
sudo docker rm devsecops-ecr-test
```

The image remains stored in ECR and can be used in subsequent lessons.

---

## 21. Troubleshooting

| Error | Possible reason | Solution |
|---|---|---|
| Cannot connect to Docker daemon | Docker service stopped | Start Docker using systemctl |
| AccessDeniedException | Missing IAM permissions | Verify workstation role policies |
| no basic auth credentials | Docker not authenticated | Run ECR login command again |
| Repository does not exist | Incorrect name or region | Verify ECR repository |
| No space left on device | Workstation disk full | Check df -h and Docker storage |
| Manifest unknown | Incorrect image tag | Verify image tag in ECR |
| Connection timed out | No internet connectivity | Verify public IP, route table, IGW and outbound access |
| ImageTagAlreadyExistsException | Immutable tag already exists | Use a new image tag |
| Container exits immediately | Application startup failure | Check Docker logs |
| Health check unhealthy | Application health endpoint unavailable | Check application logs and endpoint |

### Useful troubleshooting commands

List all containers:

```bash
sudo docker ps -a
```

Display container logs:

```bash
sudo docker logs devsecops-ecr-test
```

Check Docker disk usage:

```bash
sudo docker system df
```

List Docker images:

```bash
sudo docker image ls
```

Inspect an image:

```bash
sudo docker image inspect devsecops-flask-app:lesson11-v1
```

Check disk space:

```bash
df -h
```

Check AWS identity:

```bash
aws sts get-caller-identity
```

Check ECR repository:

```bash
aws ecr describe-repositories \
  --repository-names devsecops-flask-app \
  --region ap-south-1
```

---

## 22. Cost Management

| Resource | Cost consideration |
|---|---|
| Workstation EC2 | EC2 compute and EBS charges |
| Docker | No separate Docker Engine license charge for this project usage |
| Amazon ECR | Image storage and applicable data transfer charges |
| NAT Gateway | Not required under the public-workstation configuration |
| ECR scanning | Advanced scanning features may have separate charges |

### Cost-saving recommendations

1. Do not keep a NAT Gateway running when it is not required.
2. Avoid building duplicate images unnecessarily.
3. Use meaningful image tags.
4. Remove unused local Docker images when appropriate.
5. Remove obsolete ECR images when they are no longer needed.
6. Retain the `lesson11-v1` image because later lessons use it.

Do not delete the ECR repository at the end of Lesson 11.

---

## 23. Lesson 11 Final Outcome

After successful implementation:

- Docker is available on workstation EC2.
- The Flask application has been containerized.
- Dockerfile and .dockerignore have been created.
- The Docker image has been built successfully.
- The application container has been tested locally.
- The private ECR repository has been created.
- Workstation IAM permissions have been configured.
- Docker has authenticated with ECR.
- The image has been pushed successfully.
- The image has been verified in ECR.
- The image has been pulled and tested again.

**ECR image reference:**

```text
559148370687.dkr.ecr.ap-south-1.amazonaws.com/devsecops-flask-app:lesson11-v1
```

This image will be used in Lesson 12 for Trivy vulnerability scanning and in the upcoming ECS deployment lessons.

---

## 24. GitHub Commit and Push Commands

After completing the practical implementation, verify the files:

```bash
git status
```

Add the Lesson 11 documentation and Docker configuration:

```bash
git add Dockerfile .dockerignore docs/lesson-11-docker-ecr.md
```

Commit:

```bash
git commit -m "Complete Lesson 11 Docker and ECR integration"
```

Push:

```bash
git push origin main
```

**Important:** The existing Lesson 10 CodePipeline may automatically trigger when changes are pushed to the `main` branch. Temporarily disable automatic source change detection or use appropriate path filters before pushing documentation-only changes. Restore the normal trigger configuration afterward.

---

## 25. Next Lesson

**Lesson 12 – Trivy Container Image Security Scanning**

In Lesson 12, we will:

1. Install and configure Trivy.
2. Scan the Docker image.
3. Understand Critical, High, Medium and Low vulnerabilities.
4. Generate vulnerability reports.
5. Configure a security gate.
6. Test a failed security scan.
7. Prevent vulnerable images from proceeding to deployment.

The ECR image created in Lesson 11 will be used as the input for the Trivy security scanning process.
