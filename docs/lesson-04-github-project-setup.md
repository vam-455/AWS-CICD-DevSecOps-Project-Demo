# Lesson 4 – GitHub Project Setup

## 1. Objective

The objective of this lesson was to prepare the application source code and GitHub repository for the AWS DevSecOps CI/CD project.

A Python Flask application was developed to support two deployment pipelines:

1. EC2 deployment using AWS CodeDeploy.
2. ECS Blue/Green deployment using Amazon ECR, ECS and CodeDeploy.

## 2. Application Technology

| Component | Technology |
|---|---|
| Programming Language | Python |
| Web Framework | Flask |
| Application Server | Gunicorn |
| Unit Testing | Pytest |
| Code Coverage | Pytest-Cov |
| Source Repository | GitHub |
| Code Quality Configuration | SonarQube |

## 3. Repository Structure

```text
AWS-CICD-DevSecOps-Project-Demo/
├── app/
│   ├── __init__.py
│   └── routes.py
├── tests/
│   └── test_app.py
├── docs/
├── requirements.txt
├── requirements-dev.txt
├── sonar-project.properties
├── .gitignore
└── README.md
```

## 4. Application Endpoints

| Endpoint | Purpose |
|---|---|
| `/` | Displays application information |
| `/health` | Returns application health status |

The health endpoint will also be used later for application health checks.

## 5. Dependencies

The application dependencies are maintained in `requirements.txt`.

- Flask – Web application framework.
- Gunicorn – Production WSGI server.

Development dependencies are maintained in `requirements-dev.txt`.

- Pytest – Automated testing.
- Pytest-Cov – Code coverage reporting.

## 6. SonarQube Configuration

The `sonar-project.properties` file was created with:

- Project key and project name.
- Source directory.
- Test directory.
- Python version.
- Coverage report location.

The actual SonarQube analysis and Quality Gate configuration will be completed in later lessons.

## 7. Application Testing

The application was tested using its two endpoints:

```bash
curl http://localhost:5000/
curl http://localhost:5000/health
```

Automated tests were executed using:

```bash
pytest -v
```

Coverage was generated using:

```bash
pytest --cov=app --cov-report=term-missing --cov-report=xml:coverage.xml
```

## 8. GitHub Activities

The application source code, testing files, dependencies, SonarQube configuration and project README were added to the GitHub repository.

The changes were committed and pushed to the main branch.

## 9. Outcome

The GitHub repository now contains a common Flask application that can be used by both the EC2 and ECS deployment pipelines.

The repository is prepared for the next stages of SonarQube installation, static code analysis and Quality Gate configuration.
