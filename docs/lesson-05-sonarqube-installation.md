# Lesson 5 – SonarQube Installation Using Docker

## 1. Objective

The objective of this lesson was to install SonarQube Community Build on the AWS workstation EC2 instance using Docker.

SonarQube will be used for static code analysis, identifying bugs, vulnerabilities and code smells before application deployment.

## 2. Infrastructure Details

| Component | Configuration |
|---|---|
| Cloud Provider | AWS |
| Region | ap-south-1 |
| Operating System | Amazon Linux 2023 |
| EC2 Instance | t3.large (planned configuration) |
| Container Platform | Docker |
| Code Quality Tool | SonarQube Community Build |
| Database | PostgreSQL |
| SonarQube Port | 9000 |

## 3. Docker Installation

Docker was installed and configured on the workstation EC2 instance.

The Docker service was enabled to start automatically after system reboot.

## 4. Linux Kernel Configuration

The following Linux kernel parameters were configured to meet SonarQube Elasticsearch requirements:

- vm.max_map_count = 524288
- fs.file-max = 131072

## 5. Docker Architecture

Two containers were configured using Docker Compose:

1. SonarQube Community Build.
2. PostgreSQL database.

Persistent Docker volumes were configured for SonarQube and PostgreSQL data.

## 6. SonarQube Configuration

SonarQube was configured to connect to PostgreSQL using Docker Compose service networking.

Port 9000 was configured for dashboard access.

Database credentials were stored separately in a protected environment file.

## 7. Network Security

The EC2 security group was configured to allow TCP port 9000 only from the authorized client IP address.

Public access from all IP addresses was not enabled.

## 8. Dashboard Verification

The SonarQube dashboard was accessed through the workstation EC2 public IP and port 9000.

The default administrator password was changed after the initial login.

## 9. Project Creation

A SonarQube project was created with:

- Project name: AWS DevSecOps Demo
- Project key: aws-devsecops-demo

## 10. Outcome

SonarQube Community Build was configured using Docker on the workstation EC2 instance.

The installation provides the code quality analysis platform for the project's two CI/CD pipelines.

The next lesson will cover SonarScanner configuration, code analysis and Quality Gates.
