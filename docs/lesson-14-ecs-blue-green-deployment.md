# Lesson 14 – AWS CodeDeploy ECS Blue/Green Deployment

## 1. Introduction

In Lesson 13, we configured the Amazon ECS infrastructure required to run our Flask application using AWS Fargate.

In this lesson, we configure AWS CodeDeploy to perform Blue/Green deployments for our ECS application.

Blue/Green deployment is a deployment strategy in which two separate application environments are maintained:

- **Blue environment:** Runs the currently deployed application version.
- **Green environment:** Runs the replacement application version.

The new application version is deployed and tested in the Green environment before production traffic is switched from Blue to Green.

This approach helps reduce application downtime and provides a controlled deployment and rollback process.

## 2. Objectives

The objectives of Lesson 14 are:

1. Verify the ECS infrastructure created in Lesson 13.
2. Configure the IAM service role required by CodeDeploy.
3. Create an AWS CodeDeploy application for ECS.
4. Create an ECS Blue/Green deployment group.
5. Configure the Application Load Balancer listeners and target groups.
6. Register a new ECS task definition revision.
7. Create the ECS AppSpec deployment file.
8. Upload the deployment artifact to Amazon S3.
9. Perform an ECS Blue/Green deployment.
10. Verify the deployment and understand rollback.

## 3. Architecture

The following AWS services are used in this implementation:

| AWS Service | Purpose |
|---|---|
| Amazon ECR | Stores Docker container images |
| Amazon ECS | Manages containerized applications |
| AWS Fargate | Runs ECS containers without managing EC2 instances |
| AWS CodeDeploy | Manages ECS Blue/Green deployments |
| Application Load Balancer | Distributes incoming application traffic |
| Amazon S3 | Stores deployment artifacts |
| AWS IAM | Provides permissions to AWS services |
| Amazon CloudWatch | Stores application container logs |

### Application deployment flow

1. The Flask application is packaged into a Docker image.
2. The Docker image is stored in Amazon ECR.
3. ECS uses the task definition to run the container using Fargate.
4. The ECS service maintains the required number of running tasks.
5. CodeDeploy creates a replacement task set for a new deployment.
6. The Application Load Balancer directs test traffic to the replacement environment.
7. After successful verification, CodeDeploy shifts production traffic to the replacement environment.
8. The original task set is terminated after the configured termination wait period.

## 4. AWS Environment Details

The following configuration is used in this project.

| Configuration | Value |
|---|---|
| AWS Region | ap-south-1 (Mumbai) |
| AWS Account ID | 559148370687 |
| VPC | vpc-0593e51a1d7ab28ad |
| VPC CIDR | 10.20.0.0/16 |
| ECS Cluster | devsecops-ecs-cluster |
| ECS Service | devsecops-ecs-service |
| ECS Task Definition Family | devsecops-flask-task |
| Container Name | flask-app |
| Container Port | 8000 |
| ECS Launch Type | Fargate |
| ECR Repository | devsecops-flask-app |
| Initial Docker Image | lesson11-v1 |
| ALB | devsecops-ecs-alb |
| Production Listener | HTTP 80 |
| Test Listener | HTTP 8080 |
| Blue Target Group | devsecops-ecs-blue-tg |
| Green Target Group | devsecops-ecs-green-tg |
| CodeDeploy Application | devsecops-ecs-app |
| CodeDeploy Deployment Group | devsecops-ecs-deployment-group |
| S3 Artifact Bucket | aws-devsecops-artifacts-559148370687-ap-south-1 |

### Network configuration

The ECS service uses the existing public subnets:

- subnet-0b7e65d57d92ff8ad
- subnet-048d7db867513d541

The Fargate tasks receive public IP addresses in this cost-conscious lab configuration.

The Application Load Balancer is internet-facing.

The task security group allows inbound TCP port 8000 only from the ALB security group.

The ALB security group allows HTTP traffic on port 80 and test traffic on port 8080 from the configured sources.

**NAT Gateway:** This implementation does not require a NAT Gateway because the Fargate tasks use public subnets with public IP addresses.

This configuration is intended for a learning environment. Production deployments should generally use private subnets with controlled outbound access and appropriate VPC endpoints where practical.

## 5. Step 1 – Verify ECS Infrastructure

Before configuring CodeDeploy, verify that the ECS resources from Lesson 13 are available.

### 5.1 Verify AWS identity

```bash
aws sts get-caller-identity
```

Confirm that the AWS account ID is:

```text
559148370687
```

### 5.2 Verify ECS cluster

```bash
aws ecs describe-clusters \
  --clusters devsecops-ecs-cluster \
  --region ap-south-1
```

Expected cluster status:

```text
ACTIVE
```

### 5.3 Verify ECS service

```bash
aws ecs describe-services \
  --cluster devsecops-ecs-cluster \
  --services devsecops-ecs-service \
  --region ap-south-1 \
  --query 'services[0].{Status:status,Controller:deploymentController.type,Desired:desiredCount,Running:runningCount,TaskDefinition:taskDefinition}' \
  --output table
```

Verify the following:

- Service status is ACTIVE.
- Deployment controller is CODE_DEPLOY.
- Desired count is configured as required.
- Running count matches the desired count when the service is running.

The deployment controller must be:

```text
CODE_DEPLOY
```

If the service is stopped with desired count zero, restore it before the deployment:

```bash
aws ecs update-service \
  --cluster devsecops-ecs-cluster \
  --service devsecops-ecs-service \
  --desired-count 1 \
  --region ap-south-1
```

Wait until the ECS task is running and healthy.

### 5.4 Verify ALB

```bash
aws elbv2 describe-load-balancers \
  --names devsecops-ecs-alb \
  --region ap-south-1
```

The ALB should be in the ACTIVE state.

### 5.5 Verify target groups

```bash
aws elbv2 describe-target-groups \
  --names devsecops-ecs-blue-tg devsecops-ecs-green-tg \
  --region ap-south-1 \
  --query 'TargetGroups[].{Name:TargetGroupName,Port:Port,TargetType:TargetType,HealthCheck:HealthCheckPath}' \
  --output table
```

Expected configuration:

| Property | Value |
|---|---|
| Target type | IP |
| Protocol | HTTP |
| Port | 8000 |
| Health check path | /health |
| Success code | 200 |

Both target groups must be associated with the existing ALB.

## 6. Step 2 – Configure IAM Role for CodeDeploy

AWS CodeDeploy requires an IAM service role to interact with ECS and Elastic Load Balancing.

The role used in this project is:

```text
devsecops-codedeploy-ecs-role
```

### 6.1 Verify trust relationship

Open:

AWS Console → IAM → Roles → devsecops-codedeploy-ecs-role → Trust relationships.

The role must trust the CodeDeploy service.

Expected trust policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "codedeploy.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
```

The important configuration is:

```json
"Service": "codedeploy.amazonaws.com"
```

This allows AWS CodeDeploy to assume the IAM role.

### 6.2 Attach the required policy

Navigate to:

IAM → Roles → devsecops-codedeploy-ecs-role → Permissions.

Attach the AWS managed policy:

```text
AWSCodeDeployRoleForECS
```

Verify the attached policy:

```bash
aws iam list-attached-role-policies \
  --role-name devsecops-codedeploy-ecs-role
```

Expected policy ARN:

```text
arn:aws:iam::aws:policy/AWSCodeDeployRoleForECS
```

Do not use AdministratorAccess as a workaround.

### 6.3 Purpose of the IAM role

The CodeDeploy service role allows CodeDeploy to perform the required ECS and load-balancer operations during deployment.

Examples include:

- Managing replacement ECS task sets.
- Working with the configured target groups.
- Updating the relevant load-balancer traffic configuration.
- Managing the deployment lifecycle.

## 7. Step 3 – Create CodeDeploy Application

Navigate to:

AWS Console → CodeDeploy → Applications.

Select Create application.

Configure:

| Field | Value |
|---|---|
| Application name | devsecops-ecs-app |
| Compute platform | Amazon ECS |

Select Create application.

The application should appear as:

```text
devsecops-ecs-app
```

This application is separate from the existing EC2 CodeDeploy application:

```text
devsecops-ec2-app
```

The existing EC2 application and deployment group must be preserved.

## 8. Step 4 – Create ECS Deployment Group

Open:

CodeDeploy → Applications → devsecops-ecs-app.

Select Create deployment group.

### 8.1 General configuration

| Field | Value |
|---|---|
| Deployment group name | devsecops-ecs-deployment-group |
| Service role | devsecops-codedeploy-ecs-role |

### 8.2 Environment configuration

Select the ECS environment.

| Field | Value |
|---|---|
| ECS Cluster | devsecops-ecs-cluster |
| ECS Service | devsecops-ecs-service |

This connects the CodeDeploy deployment group to the existing ECS service.

### 8.3 Load balancer configuration

Select the existing ALB:

```text
devsecops-ecs-alb
```

Configure:

| Listener | Purpose |
|---|---|
| HTTP 80 | Production traffic |
| HTTP 8080 | Test traffic |

The production listener receives normal application requests.

The test listener is used to validate the replacement task set before production traffic is shifted.

### 8.4 Target group configuration

Select the two existing target groups:

| Target group | Name |
|---|---|
| Target group 1 | devsecops-ecs-blue-tg |
| Target group 2 | devsecops-ecs-green-tg |

Both target groups must:

- Use IP target type.
- Use HTTP protocol.
- Listen on port 8000.
- Use the /health health-check endpoint.
- Be associated with the same ALB.

CodeDeploy determines which target group is serving the original task set and which will serve the replacement task set.

### 8.5 Traffic configuration

For this lab, use the immediate traffic rerouting strategy.

The deployment process will:

1. Create the replacement task set.
2. Register replacement tasks in the alternate target group.
3. Wait for health checks.
4. Shift production traffic to the replacement task set.
5. Terminate the original task set after the configured wait period.

The test listener is available for testing the replacement task set during the deployment lifecycle.

### 8.6 Original task set termination

Configure the original task set termination wait period as:

```text
0 days
0 hours
5 minutes
```

This retains the original task set for five minutes after traffic shifting.

The purpose is to provide a short period during which a rollback can be initiated if a problem is detected.

After the termination wait period, CodeDeploy terminates the original task set.

### 8.7 Advanced configuration

For the initial lab deployment:

- Leave SNS notifications unconfigured.
- Configure automatic rollback for deployment failures if available.
- Leave optional CloudWatch alarms unconfigured unless suitable alarms have already been created.

Select Create deployment group.

## 9. Step 5 – Register a New ECS Task Definition Revision

The existing task definition is:

```text
devsecops-flask-task:1
```

For the first deployment, create a new revision using the existing image.

This allows us to practise the Blue/Green deployment process without changing the Docker image.

### 9.1 Export the existing task definition

```bash
aws ecs describe-task-definition \
  --task-definition devsecops-flask-task:1 \
  --region ap-south-1 \
  --query taskDefinition \
  --output json > taskdef-source.json
```

### 9.2 Remove read-only response fields

The describe-task-definition response includes AWS-generated fields that cannot be supplied when registering a new revision.

Use jq to remove them:

```bash
jq 'del(
  .taskDefinitionArn,
  .revision,
  .status,
  .requiresAttributes,
  .compatibilities,
  .registeredAt,
  .registeredBy,
  .deregisteredAt
)' taskdef-source.json > taskdef-lesson14.json
```

This preserves the existing container configuration, image, CPU, memory, roles, logging and networking-related task settings where present.

### 9.3 Validate JSON

```bash
python -m json.tool taskdef-lesson14.json
```

### 9.4 Register new revision

```bash
aws ecs register-task-definition \
  --cli-input-json file://taskdef-lesson14.json \
  --region ap-south-1
```

Expected new revision:

```text
devsecops-flask-task:2
```

### 9.5 Verify revision

```bash
aws ecs describe-task-definition \
  --task-definition devsecops-flask-task:2 \
  --region ap-south-1 \
  --query 'taskDefinition.{Family:family,Revision:revision,Status:status}' \
  --output table
```

The new revision should be ACTIVE.

Registering the revision does not immediately change the running ECS service. The new revision will be used when CodeDeploy performs the deployment.

## 10. Step 6 – Create ECS AppSpec File

The AppSpec file is the deployment specification used by CodeDeploy.

It identifies the ECS task definition and the container that receives load-balancer traffic.

Create:

```text
appspec-ecs.yml
```

### 10.1 Get the new task definition ARN

```bash
aws ecs describe-task-definition \
  --task-definition devsecops-flask-task:2 \
  --region ap-south-1 \
  --query 'taskDefinition.taskDefinitionArn' \
  --output text
```

Expected ARN:

```text
arn:aws:ecs:ap-south-1:559148370687:task-definition/devsecops-flask-task:2
```

### 10.2 AppSpec configuration

```yaml
version: 0.0

Resources:
  - TargetService:
      Type: AWS::ECS::Service
      Properties:
        TaskDefinition: "arn:aws:ecs:ap-south-1:559148370687:task-definition/devsecops-flask-task:2"
        LoadBalancerInfo:
          ContainerName: "flask-app"
          ContainerPort: 8000
```

### 10.3 Explanation

| Property | Description |
|---|---|
| version | AppSpec format version |
| Resources | Resources used in the deployment |
| TargetService | Identifies the deployment target |
| Type | AWS::ECS::Service |
| TaskDefinition | ARN of the ECS task definition |
| ContainerName | Name of the application container |
| ContainerPort | Application container port |

The container name and port must match the ECS task definition.

For this initial manual deployment, the task definition ARN is specified directly.

For the future automated ECS pipeline, the build process will generate the deployment artifacts using the appropriate task-definition placeholder and CodeDeploy artifact substitution process.

### 10.4 Validate YAML

If PyYAML is installed:

```bash
python -c "import yaml; yaml.safe_load(open('appspec-ecs.yml')); print('AppSpec YAML is valid')"
```

If required:

```bash
python -m pip install PyYAML
```

## 11. Step 7 – Upload AppSpec to Amazon S3

Reuse the existing S3 artifact bucket:

```text
aws-devsecops-artifacts-559148370687-ap-south-1
```

### 11.1 Create deployment directory

From the project directory:

```bash
mkdir -p deployment/ecs
```

Copy the AppSpec file:

```bash
cp appspec-ecs.yml deployment/ecs/
```

### 11.2 Upload to S3

```bash
aws s3 cp deployment/ecs/appspec-ecs.yml \
  s3://aws-devsecops-artifacts-559148370687-ap-south-1/ecs-lesson14/appspec-ecs.yml \
  --region ap-south-1
```

### 11.3 Verify upload

```bash
aws s3 ls \
  s3://aws-devsecops-artifacts-559148370687-ap-south-1/ecs-lesson14/ \
  --region ap-south-1
```

Expected object:

```text
appspec-ecs.yml
```

Keep the S3 bucket private.

## 12. Step 8 – Create the First ECS Blue/Green Deployment

Navigate to:

AWS Console → CodeDeploy → Applications → devsecops-ecs-app.

Open the deployment group:

```text
devsecops-ecs-deployment-group
```

Select Create deployment.

### 12.1 Configure deployment revision

Select the S3 revision source.

| Field | Value |
|---|---|
| Revision type | Amazon S3 |
| S3 bucket | aws-devsecops-artifacts-559148370687-ap-south-1 |
| Object key | ecs-lesson14/appspec-ecs.yml |
| Revision file type | YAML |

If the console asks for an S3 URI, use:

```text
s3://aws-devsecops-artifacts-559148370687-ap-south-1/ecs-lesson14/appspec-ecs.yml
```

If the console requests an object version, select the uploaded object version where applicable.

### 12.2 Deployment description

Enter:

```text
Lesson 14 - First ECS Blue Green deployment
```

Select Create deployment.

### 12.3 Monitor deployment

CodeDeploy will coordinate the deployment process.

The expected sequence is:

1. CodeDeploy identifies the original ECS task set.
2. ECS creates a replacement task set using the new task definition.
3. Fargate starts the replacement application containers.
4. The replacement tasks are registered with the alternate target group.
5. ALB performs health checks against /health.
6. The test listener can be used to test the replacement environment.
7. Production traffic is shifted to the replacement task set.
8. The original task set is terminated after the configured wait period.

The deployment status should eventually become:

```text
Succeeded
```

Do not manually modify the ALB listener rules or target groups while CodeDeploy is managing a deployment.

## 13. Step 9 – Verify Deployment

### 13.1 Verify ECS service

```bash
aws ecs describe-services \
  --cluster devsecops-ecs-cluster \
  --services devsecops-ecs-service \
  --region ap-south-1 \
  --query 'services[0].{Controller:deploymentController.type,TaskDefinition:taskDefinition,Desired:desiredCount,Running:runningCount}' \
  --output table
```

Expected task definition after the deployment:

```text
devsecops-flask-task:2
```

The deployment controller should remain:

```text
CODE_DEPLOY
```

### 13.2 Verify CodeDeploy deployment history

```bash
aws deploy list-deployments \
  --application-name devsecops-ecs-app \
  --deployment-group-name devsecops-ecs-deployment-group \
  --region ap-south-1
```

Open the latest deployment in the AWS Console and verify its final status.

### 13.3 Get ALB DNS name

```bash
aws elbv2 describe-load-balancers \
  --names devsecops-ecs-alb \
  --region ap-south-1 \
  --query 'LoadBalancers[0].DNSName' \
  --output text
```

Copy the returned DNS name.

### 13.4 Test application

Open:

```text
http://YOUR-ALB-DNS-NAME/
```

Expected application response:

```json
{
  "application": "AWS DevSecOps Demo",
  "message": "Welcome to our CI/CD project",
  "status": "Running"
}
```

Test health:

```text
http://YOUR-ALB-DNS-NAME/health
```

Expected response:

```json
{
  "status": "UP",
  "application": "AWS DevSecOps Demo"
}
```

Test the about endpoint:

```text
http://YOUR-ALB-DNS-NAME/about
```

Expected response:

```json
{
  "application": "AWS DevSecOps Demo",
  "purpose": "Quality Gate failure testing",
  "version": "1.0"
}
```

### 13.5 Verify target health

Get the Green target group ARN:

```bash
aws elbv2 describe-target-groups \
  --names devsecops-ecs-green-tg \
  --region ap-south-1 \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text
```

Use the returned ARN:

```bash
aws elbv2 describe-target-health \
  --target-group-arn YOUR_GREEN_TARGET_GROUP_ARN \
  --region ap-south-1
```

Repeat for Blue if required.

After a successful deployment and termination wait period, the old target group may no longer have registered targets. That is expected.

## 14. Step 10 – Understand Rollback

Rollback restores the previous application version if a new deployment fails.

Example:

- Blue contains the previous application version.
- Green contains the new application version.
- CodeDeploy shifts production traffic to Green.
- The new application experiences errors.
- The previous version may need to be restored.

CodeDeploy supports automatic rollback for configured deployment failure events and manual rollback actions where available.

### Manual rollback process

1. Open AWS CodeDeploy.
2. Select devsecops-ecs-app.
3. Open the deployment group.
4. Open deployment history.
5. Select the deployment.
6. Use the available rollback action, such as Create rollback, if the deployment state supports it.
7. Monitor the rollback operation.

The original task set must still be available for a direct traffic rollback to that version.

After the termination wait period, the original task set may already have been removed. In that case, CodeDeploy may need to create a new deployment using the previous task definition revision rather than simply restoring the old task set.

Never manually modify target groups or listeners while a deployment or rollback is in progress.

## 15. Step 11 – GitHub Repository Structure

The project repository should maintain separate deployment configurations for EC2 and ECS.

Expected structure:

```text
AWS-CICD-DevSecOps-Project-Demo/
│
├── app/
│   ├── __init__.py
│   └── routes.py
│
├── tests/
│
├── scripts/
│   └── security/
│       └── scan-image.sh
│
├── deployment/
│   └── ecs/
│       └── appspec-ecs.yml
│
├── docs/
│   └── lesson-14-ecs-blue-green-deployment.md
│
├── Dockerfile
├── requirements.txt
├── requirements-dev.txt
├── buildspec.yml
├── buildspec-ecs.yml
├── appspec.yml
├── appspec-ecs.yml
├── taskdef.json
└── sonar-project.properties
```

Important:

- appspec.yml is maintained for EC2 CodeDeploy.
- appspec-ecs.yml is maintained for ECS CodeDeploy.
- buildspec.yml belongs to the EC2 build process.
- buildspec-ecs.yml belongs to the ECS build process.
- taskdef.json will be used in the automated ECS deployment workflow.

Do not overwrite the existing EC2 configuration.

## 16. Step 12 – Commit and Push Documentation

Check repository changes:

```bash
git status
```

Add Lesson 14 documentation and deployment configuration:

```bash
git add appspec-ecs.yml deployment/ecs docs/lesson-14-ecs-blue-green-deployment.md
```

Commit:

```bash
git commit -m "Document Lesson 14 ECS Blue Green deployment"
```

Push:

```bash
git push origin main
```

The existing EC2 CodePipeline may also trigger because it monitors the main branch.

Preserve the EC2 pipeline. We will configure the separate ECS pipeline in the upcoming lessons.

## 17. Troubleshooting

### Issue 1 – ECS service deployment controller is incorrect

Check:

```bash
aws ecs describe-services \
  --cluster devsecops-ecs-cluster \
  --services devsecops-ecs-service \
  --region ap-south-1 \
  --query 'services[0].deploymentController.type'
```

Expected:

```text
CODE_DEPLOY
```

The ECS service must use the CodeDeploy deployment controller for this deployment strategy.

### Issue 2 – CodeDeploy cannot assume the IAM role

Verify:

- IAM role exists.
- Trust relationship includes codedeploy.amazonaws.com.
- AWSCodeDeployRoleForECS is attached.
- The deployment group uses the correct role ARN.

### Issue 3 – Target group health check fails

Verify:

- Flask application is running.
- Container port is 8000.
- Health endpoint is /health.
- Health endpoint returns HTTP 200.
- Task security group allows inbound TCP 8000 from the ALB security group.
- ALB and target groups are configured correctly.

### Issue 4 – Task cannot pull the ECR image

Verify:

- The image exists in the ECR repository.
- The task execution role is configured correctly.
- The task execution role has AmazonECSTaskExecutionRolePolicy.
- The task has the network access required to retrieve the image and send logs.

For the public-subnet lab design, verify the task has a public IP and its subnet route table and security group permit the required outbound traffic.

### Issue 5 – AppSpec deployment fails

Verify:

- YAML indentation is correct.
- AppSpec version is 0.0.
- The task definition ARN exists.
- Container name is flask-app.
- Container port is 8000.
- The deployment artifact points to the correct S3 object.

### Issue 6 – Deployment fails during traffic shifting

Check:

- Both target groups exist.
- Both target groups are associated with the same ALB.
- Production listener is configured correctly.
- Test listener is configured correctly.
- Replacement tasks pass health checks.
- CodeDeploy has the required IAM permissions.

Review the deployment events in CodeDeploy and ECS service events to identify the actual failure.

## 18. Cost Management

This project uses AWS resources that can generate ongoing charges.

| Resource | Cost consideration |
|---|---|
| ECS Fargate | Compute charges while tasks are running |
| Application Load Balancer | Hourly and capacity-related charges while provisioned |
| Amazon ECR | Image storage charges |
| CloudWatch Logs | Log ingestion and storage charges |
| Amazon S3 | Artifact storage charges |
| CodeDeploy | No separate charge for standard CodeDeploy deployment operations |

After completing the lesson, if taking a break, set the ECS service desired count to zero:

```bash
aws ecs update-service \
  --cluster devsecops-ecs-cluster \
  --service devsecops-ecs-service \
  --desired-count 0 \
  --region ap-south-1
```

Before the next deployment exercise, restore the desired count:

```bash
aws ecs update-service \
  --cluster devsecops-ecs-cluster \
  --service devsecops-ecs-service \
  --desired-count 1 \
  --region ap-south-1
```

Setting desired count to zero stops the Fargate tasks but does not stop Application Load Balancer charges.

Do not delete the ECS service, ALB, target groups or CodeDeploy deployment group if they are required for upcoming lessons.

## 19. Lesson 14 – Final Completion Checklist

- [ ] Verified ECS cluster and service.
- [ ] Verified CODE_DEPLOY deployment controller.
- [ ] Verified CodeDeploy IAM role and trust relationship.
- [ ] Attached AWSCodeDeployRoleForECS policy.
- [ ] Created CodeDeploy application devsecops-ecs-app.
- [ ] Created deployment group devsecops-ecs-deployment-group.
- [ ] Configured ECS cluster and service.
- [ ] Configured ALB production and test listeners.
- [ ] Configured Blue and Green target groups.
- [ ] Registered ECS task definition revision 2.
- [ ] Created and validated appspec-ecs.yml.
- [ ] Uploaded AppSpec file to Amazon S3.
- [ ] Performed the first ECS Blue/Green deployment.
- [ ] Verified CodeDeploy deployment status.
- [ ] Verified application health endpoint.
- [ ] Understood the rollback process.
- [ ] Updated GitHub documentation.
- [ ] Committed and pushed Lesson 14 changes.

## 20. Conclusion

In Lesson 14, we configure AWS CodeDeploy to manage Blue/Green deployments for our ECS application.

We connect CodeDeploy with the existing ECS service, Application Load Balancer and two target groups.

We also create a new ECS task definition revision and an AppSpec file to specify the application deployment configuration.

The deployment process creates a replacement task set, checks application health and shifts production traffic to the replacement environment.

This provides a foundation for safer application releases and controlled rollback.

In the next stage of the project, we will integrate ECS deployment into a separate automated CI/CD pipeline using AWS CodePipeline and CodeBuild.

---

## Official AWS Documentation

- AWS CodeDeploy ECS deployments: https://docs.aws.amazon.com/codedeploy/latest/userguide/deployment-steps-ecs.html
- ECS Blue/Green deployment configuration: https://docs.aws.amazon.com/codedeploy/latest/userguide/deployment-groups-create-ecs.html
- ECS AppSpec file reference: https://docs.aws.amazon.com/codedeploy/latest/userguide/reference-appspec-file-structure-resources.html
- ECS task definitions: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_definitions.html
- AWS CodeDeploy rollback: https://docs.aws.amazon.com/codedeploy/latest/userguide/deployments-rollback-and-redeploy.html
