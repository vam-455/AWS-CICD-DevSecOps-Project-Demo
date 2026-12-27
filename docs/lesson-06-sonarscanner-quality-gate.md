# Lesson 6 – SonarScanner Installation and Quality Gate Configuration

## 1. Objective

The objective of this lesson was to install SonarScanner CLI, connect it to the SonarQube server, perform static code analysis on the Flask application, generate code coverage reports, and understand Quality Gate enforcement.

## 2. SonarScanner Installation

Installed SonarScanner CLI on the workstation EC2 instance.

Verified the installation using:

```bash
sonar-scanner --version
sonar-scanner -h
```

SonarScanner runs outside the SonarQube Docker containers and analyses the checked-out application source code.

## 3. SonarQube Authentication

Created a project analysis token for the AWS DevSecOps Demo project.

Configured the token securely using the `SONAR_TOKEN` environment variable.

The authentication token was not committed to GitHub.

## 4. Project Configuration

Configured `sonar-project.properties` with:

- Project key: `aws-devsecops-demo`
- Project name: AWS DevSecOps Demo
- Source directory: `app`
- Test directory: `tests`
- Python version: 3.9
- Coverage report: `coverage.xml`

## 5. Test Coverage

Executed automated tests using:

```bash
python -m pytest --cov=app --cov-report=term-missing --cov-report=xml:coverage.xml
```

Generated the XML coverage report required by SonarQube.

## 6. Static Code Analysis

Executed:

```bash
sonar-scanner
```

The scanner collected source code and test coverage information and submitted the analysis to SonarQube.

Verified the analysis results in the SonarQube dashboard.

## 7. Quality Gate

Reviewed the existing Quality Gate and configured a project-specific Quality Gate named:

`AWS-DevSecOps-Quality-Gate`

Proposed conditions for New Code:

- New Bugs: 0
- New Vulnerabilities: 0
- New Security Hotspots Reviewed: 100%
- New Code Coverage: At least 80%
- New Code Duplicated Lines: At most 3%

The actual conditions were reviewed against the available SonarQube edition and project results.

## 8. Pipeline Integration Concept

Understood how SonarQube Quality Gate enforcement will work in AWS CodeBuild.

A failed Quality Gate must return a failed build status and prevent CodeDeploy or ECS deployment from proceeding.

CodeBuild connectivity to the private SonarQube server will be configured during the pipeline implementation.

## 9. Security Practices

- Authentication token is kept outside GitHub.
- SonarQube port 9000 is not opened to the entire internet.
- Project analysis uses a dedicated token.
- Credentials are not printed in terminal output or build logs.

## 10. Lesson Outcome

Successfully learned the SonarScanner installation process, authentication, Python coverage generation, static code analysis, Quality Gate concepts, and pipeline enforcement requirements.

Next lesson: Lesson 7 – EC2 Deployment Setup using Nginx and AWS CodeDeploy Agent.

