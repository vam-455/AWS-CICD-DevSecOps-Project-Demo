
# Lesson 13 – ECS Fargate Infrastructure Setup

## Objective

Create the AWS infrastructure required to run the Flask application on Amazon ECS Fargate behind an Application Load Balancer.

## AWS Configuration

- Region: ap-south-1
- Account: 559148370687
- VPC: devsecops-vpc
- ECS cluster: devsecops-ecs-cluster
- ECS service: devsecops-ecs-service
- Task definition: devsecops-flask-task
- Container: flask-app
- Container port: 8000
- ECR repository: devsecops-flask-app
- Image tag: lesson11-v1

## Networking

- ALB uses two public subnets in separate Availability Zones.
- Fargate tasks use the public subnets.
- Public IP assignment is enabled for Fargate tasks.
- NAT Gateway is not used.
- Task inbound port 8000 is restricted to the ALB security group.

## Security Groups

### devsecops-alb-sg

Inbound:
- TCP 80 from 0.0.0.0/0
- TCP 8080 from administrator public IP /32

### devsecops-ecs-task-sg

Inbound:
- TCP 8000 from devsecops-alb-sg

## CloudWatch

Log group:
- /aws/ecs/devsecops-flask-app

Retention:
- 7 days

## ECS Cluster

Name:
- devsecops-ecs-cluster

Compute:
- AWS Fargate

## ECS Task Definition

Family:
- devsecops-flask-task

CPU:
- 256

Memory:
- 512 MiB

Network mode:
- awsvpc

Execution role:
- devsecops-ecs-task-execution-role

Task role:
- devsecops-ecs-task-role

Container:
- flask-app

Container port:
- 8000

Image:
- 559148370687.dkr.ecr.ap-south-1.amazonaws.com/devsecops-flask-app:lesson11-v1

## Application Load Balancer

Name:
- devsecops-ecs-alb

Scheme:
- Internet-facing

Listeners:
- HTTP 80 – production
- HTTP 8080 – test

## Target Groups

Blue:
- devsecops-ecs-blue-tg

Green:
- devsecops-ecs-green-tg

Target type:
- IP

Protocol:
- HTTP

Port:
- 8000

Health check:
- /health

Success code:
- 200

## ECS Service

Name:
- devsecops-ecs-service

Cluster:
- devsecops-ecs-cluster

Deployment controller:
- CODE_DEPLOY

Launch type:
- FARGATE

Desired count:
- 1

Initial target group:
- devsecops-ecs-blue-tg

## Verification

- ECS task reached RUNNING.
- Blue target group became healthy.
- ALB production endpoint returned HTTP 200.
- /health endpoint returned HTTP 200.
- CloudWatch container logs were visible.

## Lesson 14 Preparation

The following resources are retained for the CodeDeploy Blue/Green deployment:

- ECS cluster
- ECS service
- Task definition
- Application Load Balancer
- Production listener
- Test listener
- Blue target group
- Green target group
- CodeDeploy ECS service role

## Resource Records

- VPC ID:
- Public subnet 1 ID:
- Public subnet 2 ID:
- ALB ARN:
- ALB DNS name:
- Production listener ARN:
- Test listener ARN:
- Blue target group ARN:
- Green target group ARN:
- ECS cluster ARN:
- ECS service ARN:
- Task definition ARN:

## Result

The Flask application was deployed to Amazon ECS Fargate and exposed through an Application Load Balancer. The infrastructure is prepared for the separate ECS CodeDeploy Blue/Green deployment pipeline.

