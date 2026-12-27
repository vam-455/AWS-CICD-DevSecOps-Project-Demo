# Lesson 1 – AWS Infrastructure Setup

## Project
End-to-End AWS DevSecOps CI/CD Pipeline

**GitHub Repository:** AWS-CICD-DevSecOps-Project-Demo

**AWS Region:** ap-south-1 (Mumbai)

**Operating System:** Amazon Linux 2023

---

## 1. Objective

The objective of this lesson is to create the AWS infrastructure required for our DevSecOps CI/CD project.

We are using two EC2 instances:

1. DevSecOps Workstation
2. DevSecOps Deployment Server

The workstation will host Docker, SonarQube, AWS CLI, Git, Python, jq and Trivy.

The deployment server will host Nginx, the AWS CodeDeploy agent and the application.

We will use two independent CI/CD pipelines:

- Pipeline 1: EC2 application deployment.
- Pipeline 2: ECS Fargate Blue/Green deployment.

---

## 2. AWS Infrastructure Architecture

| Resource | Configuration |
|---|---|
| AWS Region | ap-south-1 |
| VPC Name | devsecops-vpc |
| VPC CIDR | 10.20.0.0/16 |
| Internet Gateway | devsecops-igw |
| Public Route Table | devsecops-public-rt |
| Private Route Table | devsecops-private-rt |

### Subnet Configuration

| Subnet | Availability Zone | CIDR |
|---|---|---|
| Public Subnet A | ap-south-1a | 10.20.1.0/24 |
| Public Subnet B | ap-south-1b | 10.20.2.0/24 |
| Private Subnet A | ap-south-1a | 10.20.11.0/24 |
| Private Subnet B | ap-south-1b | 10.20.12.0/24 |

The public subnets use the Internet Gateway for internet connectivity.

The private subnets are reserved for future infrastructure. No NAT Gateway has been created to avoid unnecessary costs.

---

## 3. EC2 Configuration

### Workstation EC2

| Configuration | Value |
|---|---|
| Instance Name | devsecops-workstation |
| AMI | Amazon Linux 2023 |
| Architecture | x86_64 |
| Initial Instance Type | t3.micro |
| Storage | 20 GiB gp3 |
| VPC | devsecops-vpc |
| Subnet | devsecops-public-subnet-a |
| Security Group | devsecops-workstation-sg |
| Key Pair | devsecops-workstation-key |

Responsibilities:

- Install Git.
- Install AWS CLI.
- Install Docker.
- Install Python.
- Install jq.
- Install Trivy.
- Run SonarQube using Docker.
- Perform project administration.

**Note:** Upgrade the workstation to t3.large before running SonarQube in Lesson 5.

### Deployment EC2

| Configuration | Value |
|---|---|
| Instance Name | devsecops-deployment |
| AMI | Amazon Linux 2023 |
| Architecture | x86_64 |
| Instance Type | t3.micro |
| Storage | 10 GiB gp3 |
| VPC | devsecops-vpc |
| Subnet | devsecops-public-subnet-b |
| Security Group | devsecops-deployment-sg |
| Key Pair | devsecops-deployment-key |

Responsibilities:

- Install Nginx.
- Install AWS CodeDeploy agent.
- Receive application deployment packages.
- Run the application.

---

## 4. Security Group Configuration

### Workstation Security Group

Name: devsecops-workstation-sg

| Inbound Type | Port | Source |
|---|---|---|
| SSH | 22 | My IP |

### Deployment Security Group

Name: devsecops-deployment-sg

| Inbound Type | Port | Source |
|---|---|---|
| SSH | 22 | My IP |
| HTTP | 80 | 0.0.0.0/0 |

Default outbound traffic is enabled.

SSH access is restricted to the administrator's public IP address.

---

## 5. Key Pair Configuration

Two separate RSA key pairs were created.

1. devsecops-workstation-key.pem
2. devsecops-deployment-key.pem

The private key files are stored securely on the local Windows machine.

Private key files must never be uploaded to GitHub.

---

## 6. SSH Connection Commands

### Workstation

```bash
chmod 400 devsecops-workstation-key.pem

ssh -i "devsecops-workstation-key.pem" ec2-user@WORKSTATION_PUBLIC_IP
```

### Deployment Server

```bash
chmod 400 devsecops-deployment-key.pem

ssh -i "devsecops-deployment-key.pem" ec2-user@DEPLOYMENT_PUBLIC_IP
```

Replace the public IP placeholders with the actual EC2 public IP addresses.

---

## 7. Verification Commands

Run these commands on both EC2 instances.

### Operating System

```bash
cat /etc/os-release
```

### Architecture

```bash
uname -m
```

### Memory

```bash
free -h
```

### Disk Space

```bash
df -h
```

### Hostname

```bash
hostname
```

### Private IP

```bash
hostname -I
```

---

## 8. Resource Tagging

Use consistent tags for AWS resource identification.

| Key | Value |
|---|---|
| Project | AWS-CICD-DevSecOps-Project-Demo |
| Environment | Lab |
| Component | Workstation or Deployment |

---

## 9. Security Best Practices

1. Restrict SSH access to your own public IP.
2. Do not expose SonarQube directly to the internet.
3. Never upload PEM files to GitHub.
4. Use IAM roles instead of hardcoded AWS credentials.
5. Keep application deployment resources in the correct VPC.
6. Avoid unnecessary public-facing services.
7. Monitor AWS Billing and Free Tier usage.

---

## 10. Cost Optimization

- Use small EC2 instances during initial setup.
- Upgrade the workstation only when required.
- Avoid NAT Gateway during initial implementation.
- Avoid unnecessary Elastic IP addresses.
- Stop EC2 instances when not working.
- Delete unused resources after practical exercises.
- Monitor EBS and public IPv4 charges.

Stopping an instance does not delete its EBS volumes.

---

## 11. Lesson Outcome

The AWS infrastructure foundation is prepared for the DevSecOps project.

The next lesson will cover workstation preparation and installation of:

- Git
- AWS CLI
- Docker
- Python
- jq
- Trivy

**Next Lesson:** Lesson 2 – Workstation Preparation.
