# Lesson 2 – Workstation Preparation

## Project

End-to-End AWS DevSecOps CI/CD Pipeline

**GitHub Repository:** AWS-CICD-DevSecOps-Project-Demo

**AWS Region:** ap-south-1

**Operating System:** Amazon Linux 2023

---

## 1. Objective

The objective of this lesson is to prepare the DevSecOps workstation EC2 instance by installing the tools required for our CI/CD implementation.

We installed:

1. Git
2. AWS CLI
3. Docker
4. Python
5. jq
6. Trivy

The workstation is used for project development, automation, containerization, code quality management and security scanning.

---

## 2. Workstation Architecture

The workstation EC2 runs Amazon Linux 2023.

Installed tools:

| Tool | Purpose |
|---|---|
| Git | Source code version control |
| AWS CLI | AWS resource management |
| Docker | Containerization and SonarQube |
| Python | Automation and scripting |
| jq | JSON processing |
| Trivy | Security vulnerability scanning |

SonarQube will be installed using Docker in Lesson 5.

---

## 3. System Preparation

Update Amazon Linux packages:

```bash
sudo dnf update -y
```

Check OS:

```bash
cat /etc/os-release
```

Check CPU architecture:

```bash
uname -m
```

Check memory:

```bash
free -h
```

Check storage:

```bash
df -h
```

---

## 4. Git Installation

Install Git:

```bash
sudo dnf install git -y
```

Verify:

```bash
git --version
```

Configure Git username:

```bash
git config --global user.name "Your Name"
```

Configure Git email:

```bash
git config --global user.email "your-email@example.com"
```

Verify:

```bash
git config --list
```

Git is used to manage application source code and communicate with GitHub.

---

## 5. AWS CLI Installation

AWS CLI is used to interact with AWS services through the command line.

Install AWS CLI version 2:

```bash
curl -fsSL https://awscli.amazonaws.com/v2/install.sh | sudo bash -s -- --system
```

Verify:

```bash
aws --version
```

The AWS CLI will be used to manage EC2, CodeBuild, CodePipeline, ECR and ECS.

**Security:** AWS credentials will be provided through IAM instance roles instead of permanent access keys.

---

## 6. Docker Installation

Install Docker:

```bash
sudo dnf install docker -y
```

Start Docker:

```bash
sudo systemctl start docker
```

Enable Docker at startup:

```bash
sudo systemctl enable docker
```

Check status:

```bash
sudo systemctl status docker
```

Add ec2-user to Docker group:

```bash
sudo usermod -aG docker ec2-user
```

Log out and reconnect to apply group membership.

Verify:

```bash
docker --version
```

Run test container:

```bash
docker run hello-world
```

Docker will be used to run SonarQube and build application container images.

---

## 7. Python Installation

Install Python:

```bash
sudo dnf install python3 python3-pip -y
```

Verify:

```bash
python3 --version
```

Verify pip:

```bash
pip3 --version
```

Create test directory:

```bash
mkdir -p ~/devsecops-lab
cd ~/devsecops-lab
```

Create a Python virtual environment:

```bash
python3 -m venv venv
```

Activate:

```bash
source venv/bin/activate
```

Deactivate:

```bash
deactivate
```

Python will be used for automation and application development.

---

## 8. jq Installation

Install jq:

```bash
sudo dnf install jq -y
```

Verify:

```bash
jq --version
```

Test:

```bash
echo '{"project":"DevSecOps","region":"ap-south-1"}' | jq .
```

Retrieve a specific JSON value:

```bash
echo '{"project":"DevSecOps","region":"ap-south-1"}' | jq -r '.region'
```

jq will help process AWS CLI JSON responses.

---

## 9. Trivy Installation

Trivy is used to scan container images and identify vulnerabilities.

Create repository:

```bash
cat << 'EOF' | sudo tee /etc/yum.repos.d/trivy.repo
[trivy]
name=Trivy repository
baseurl=https://aquasecurity.github.io/trivy-repo/rpm/releases/$basearch/
gpgcheck=1
enabled=1
gpgkey=https://aquasecurity.github.io/trivy-repo/rpm/public.key
EOF
```

Refresh repository metadata:

```bash
sudo dnf makecache
```

Install:

```bash
sudo dnf install trivy -y
```

Verify:

```bash
trivy --version
```

Download vulnerability database:

```bash
trivy image --download-db-only
```

Scan test image:

```bash
trivy image nginx:latest
```

Trivy will be integrated into the ECS CI/CD pipeline in Lesson 12.

---

## 10. Final Verification

Verify all tools:

```bash
git --version
aws --version
docker --version
python3 --version
pip3 --version
jq --version
trivy --version
```

Check Docker:

```bash
sudo systemctl is-active docker
```

Check Docker group:

```bash
groups
```

Check resources:

```bash
free -h
df -h
docker system df
```

---

## 11. Security Considerations

1. Do not store AWS access keys on the workstation.
2. Use IAM roles for AWS authentication.
3. Protect SSH private keys.
4. Do not expose SonarQube directly to the internet.
5. Restrict Docker group membership to trusted users.
6. Scan Docker images before pushing them to ECR.
7. Monitor workstation storage and memory.

---

## 12. Lesson Outcome

The DevSecOps workstation has been prepared with Git, AWS CLI, Docker, Python, jq and Trivy.

The workstation is ready for IAM integration and subsequent DevSecOps implementation.

**Next Lesson:** Lesson 3 – IAM Configuration.

In the next lesson, we will create IAM roles and policies for CodePipeline, CodeBuild, CodeDeploy, EC2 and ECS.
