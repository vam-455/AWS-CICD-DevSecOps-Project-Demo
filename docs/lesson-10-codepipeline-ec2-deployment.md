# Lesson 10 – AWS CodePipeline for EC2 Application Deployment

## 1. Objective

The objective of this lesson is to automate the deployment of the Flask application to an EC2 instance using AWS CodePipeline.

The pipeline integrates GitHub, AWS CodeBuild, SonarQube, Amazon S3 and AWS CodeDeploy.

## 2. Architecture

GitHub → CodePipeline → CodeBuild → SonarQube Quality Gate → BuildOutput → CodeDeploy → EC2

## 3. Existing AWS Resources

| Resource | Name |
|---|---|
| AWS Region | ap-south-1 |
| GitHub Repository | AWS-CICD-DevSecOps-Project-Demo |
| GitHub Branch | main |
| CodeBuild Project | devsecops-ec2-build |
| CodePipeline IAM Role | devsecops-codepipeline-ec2-role |
| CodeDeploy Application | devsecops-ec2-app |
| CodeDeploy Deployment Group | devsecops-ec2-deployment-group |
| Artifact Bucket | aws-devsecops-artifacts-559148370687-ap-south-1 |
| SonarQube Project | aws-devsecops-demo |

## 4. GitHub Connection

Created an AWS CodeConnections connection using the GitHub provider.

Connection name: devsecops-github-connection

Authorized access to the AWS-CICD-DevSecOps-Project-Demo repository.

The connection allows CodePipeline to retrieve source code from GitHub.

## 5. CodeBuild Configuration

Reused the existing CodeBuild project:

devsecops-ec2-build

Retained its existing standalone S3 artifact configuration.

Configured the project as a CodeBuild action inside CodePipeline.

The buildspec performs:

1. Python dependency installation.
2. Automated pytest execution.
3. Coverage report generation.
4. SonarQube analysis.
5. Quality Gate validation.
6. Application packaging.

The CodePipeline BuildOutput contains appspec.yml at the root, along with app/, scripts/ and requirements.txt.

## 6. CodePipeline Configuration

Pipeline name: devsecops-ec2-pipeline

### Source Stage

Provider: GitHub via CodeConnections

Repository: AWS-CICD-DevSecOps-Project-Demo

Branch: main

Output artifact: SourceOutput

### Build Stage

Provider: AWS CodeBuild

Project: devsecops-ec2-build

Input artifact: SourceOutput

Output artifact: BuildOutput

### Deploy Stage

Provider: AWS CodeDeploy

Application: devsecops-ec2-app

Deployment group: devsecops-ec2-deployment-group

Input artifact: BuildOutput

## 7. Deployment Process

When a developer pushes code to the main branch:

1. GitHub detects the new commit.
2. CodePipeline starts automatically.
3. Source stage retrieves the repository.
4. CodeBuild runs automated tests.
5. Coverage report is generated.
6. SonarQube performs static analysis.
7. Quality Gate validates code quality.
8. BuildOutput is produced.
9. CodeDeploy deploys the application to EC2.
10. Lifecycle scripts install dependencies and start Gunicorn.
11. ValidateService checks the Flask health endpoint.

## 8. Quality Gate Enforcement

The pipeline must stop if automated tests or the SonarQube Quality Gate fail.

The Deploy stage must not execute if the Build stage fails.

## 9. Application Verification

Application service:

sudo systemctl status aws-devsecops-app

Nginx service:

sudo systemctl status nginx

Health endpoint:

curl http://localhost/health

Home endpoint:

curl http://localhost/

## 10. Expected Result

A successful GitHub commit triggers the complete pipeline automatically.

The Flask application is deployed to EC2 after successful testing and SonarQube Quality Gate validation.

## 11. Key Learning Outcomes

- Created an automated CI/CD pipeline.
- Integrated GitHub with AWS CodePipeline.
- Reused an existing CodeBuild project.
- Integrated SonarQube Quality Gate enforcement.
- Connected CodePipeline with CodeDeploy.
- Automated EC2 application deployment.
- Understood how failed quality checks prevent deployment.

## 12. Conclusion

Lesson 10 establishes an automated CI/CD pipeline for EC2 application deployment. It ensures that source code is tested, analyzed and validated before reaching the deployment server.
