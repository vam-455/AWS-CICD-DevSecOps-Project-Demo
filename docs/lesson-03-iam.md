# Lesson 3 – AWS IAM Configuration

## Project

End-to-End AWS DevSecOps CI/CD Pipeline

**GitHub Repository:** AWS-CICD-DevSecOps-Project-Demo

**AWS Region:** ap-south-1

---

## 1. Objective

The objective of this lesson is to configure AWS Identity and Access Management (IAM) for our DevSecOps CI/CD project.

IAM controls authentication and authorization for AWS resources.

We use separate IAM roles for our EC2 and ECS pipelines to maintain security and follow the principle of least privilege.

---

## 2. IAM Concepts

### IAM User

An identity used by a human or application that requires long-term credentials.

### IAM Role

An identity that can be assumed by an authorized AWS service or user.

### IAM Policy

A JSON document that defines allowed or denied AWS actions.

### Trust Relationship

Defines which identity or AWS service can assume an IAM role.

### Instance Profile

A container through which an IAM role is associated with an EC2 instance.

---

## 3. IAM Roles Created

| No. | Role Name | Trusted Service |
|---|---|---|
| 1 | devsecops-codepipeline-ec2-role | CodePipeline |
| 2 | devsecops-codepipeline-ecs-role | CodePipeline |
| 3 | devsecops-codebuild-ec2-role | CodeBuild |
| 4 | devsecops-codebuild-ecs-role | CodeBuild |
| 5 | devsecops-codedeploy-ec2-role | CodeDeploy |
| 6 | devsecops-codedeploy-ecs-role | CodeDeploy |
| 7 | devsecops-ec2-codedeploy-instance-role | EC2 |
| 8 | devsecops-workstation-ec2-role | EC2 |
| 9 | devsecops-ecs-task-execution-role | ECS Tasks |
| 10 | devsecops-ecs-task-role | ECS Tasks |

---

## 4. CodePipeline IAM Roles

Two independent IAM roles were created.

### EC2 Pipeline

Role:

devsecops-codepipeline-ec2-role

Responsibilities:

- Access S3 pipeline artifacts.
- Trigger CodeBuild.
- Retrieve build status.
- Initiate CodeDeploy deployments.
- Use the GitHub source connection.

### ECS Pipeline

Role:

devsecops-codepipeline-ecs-role

Responsibilities:

- Access S3 pipeline artifacts.
- Trigger ECS CodeBuild project.
- Access required ECS deployment actions.
- Use the GitHub source connection.

Separate roles help isolate permissions between pipelines.

---

## 5. CodeBuild IAM Roles

### EC2 Pipeline CodeBuild

Role:

devsecops-codebuild-ec2-role

Required permissions:

- CloudWatch Logs.
- S3 artifact access.
- Required build service permissions.

### ECS Pipeline CodeBuild

Role:

devsecops-codebuild-ecs-role

Required permissions:

- CloudWatch Logs.
- S3 artifact access.
- ECR authentication.
- ECR image upload.
- Required Docker build permissions.

The ECR push permissions will be scoped to the project repository.

---

## 6. CodeDeploy IAM Roles

### EC2 CodeDeploy

Role:

devsecops-codedeploy-ec2-role

Managed policy:

AWSCodeDeployRole

Purpose:

Allows the CodeDeploy service to manage supported EC2 deployment operations.

### ECS CodeDeploy

Role:

devsecops-codedeploy-ecs-role

Managed policy:

AWSCodeDeployRoleForECSLimited

Purpose:

Allows CodeDeploy to manage ECS Blue/Green deployments.

The policy will be verified against the deployment configuration before production use.

---

## 7. EC2 Instance Roles

### Workstation EC2

Role:

devsecops-workstation-ec2-role

Managed policy:

AmazonSSMManagedInstanceCore

Purpose:

- Systems Manager registration.
- Session Manager access.
- Remote management.

### Deployment EC2

Role:

devsecops-ec2-codedeploy-instance-role

Purpose:

- Allow the CodeDeploy agent to retrieve deployment revisions.
- Access the project artifact bucket.
- Support EC2 deployments.

The required S3 permissions will be restricted to the project artifact bucket when it is created.

---

## 8. ECS IAM Roles

### ECS Task Execution Role

Role:

devsecops-ecs-task-execution-role

Managed policy:

AmazonECSTaskExecutionRolePolicy

Purpose:

- Pull container images from ECR.
- Send container logs to CloudWatch.
- Support common ECS task startup operations.

### ECS Task Role

Role:

devsecops-ecs-task-role

Purpose:

Provides AWS permissions to application code running inside ECS containers.

Application-specific permissions will be attached only when required.

---

## 9. EC2 IAM Role Attachment

The following roles were attached to EC2 instances.

| EC2 Instance | Attached IAM Role |
|---|---|
| devsecops-workstation | devsecops-workstation-ec2-role |
| devsecops-deployment | devsecops-ec2-codedeploy-instance-role |

The roles are attached using EC2 Actions → Security → Modify IAM role.

---

## 10. AWS CLI Verification

Verify AWS identity:

```bash
aws sts get-caller-identity --region ap-south-1
```

Verify attached EC2 role:

```bash
TOKEN=$(curl -s -X PUT \
  "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
```

```bash
curl -s \
  -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/iam/security-credentials/
```

Verify SSM agent:

```bash
sudo systemctl status amazon-ssm-agent
```

---

## 11. Security Best Practices

1. Never use AWS root account credentials for daily administration.
2. Enable MFA for administrator access.
3. Avoid hardcoded access keys.
4. Use IAM roles for AWS services.
5. Follow the principle of least privilege.
6. Separate EC2 and ECS pipeline roles.
7. Restrict S3 permissions to required artifact buckets.
8. Restrict ECR permissions to the project repository.
9. Avoid attaching AdministratorAccess to EC2 instances.
10. Review IAM policies regularly.

---

## 12. Lesson Outcome

IAM roles were created for both CI/CD pipelines.

Separate permissions are maintained for:

- CodePipeline.
- CodeBuild.
- CodeDeploy.
- EC2 instances.
- ECS task execution.
- ECS application tasks.

The workstation and deployment EC2 instances now have their respective IAM roles attached.

Resource-specific policies will be completed as the corresponding AWS resources are created.

**Next Lesson:** Lesson 4 – GitHub Project Setup.

In the next lesson, we will create the application source code, project folders, README, configuration files and GitHub repository structure.

