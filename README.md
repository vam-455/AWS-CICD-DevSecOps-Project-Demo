# End-to-End AWS DevSecOps CI/CD Project

## Project Overview

This project demonstrates an end-to-end DevSecOps
implementation using AWS, GitHub, SonarQube,
Trivy, Docker, Amazon ECR, CodeBuild,
CodePipeline, CodeDeploy and Amazon ECS.

The project implements two separate deployment pipelines.

## CI/CD Pipeline 1 – EC2 Deployment

GitHub
   |
AWS CodePipeline
   |
AWS CodeBuild
   |
SonarQube Code Analysis
   |
Quality Gate
   |
AWS CodeDeploy
   |
Amazon EC2

## CI/CD Pipeline 2 – ECS Blue/Green Deployment

GitHub
   |
AWS CodePipeline
   |
AWS CodeBuild
   |
SonarQube Code Analysis
   |
Quality Gate
   |
Trivy Image Security Scan
   |
Amazon ECR
   |
Amazon ECS Blue/Green Deployment

## Application Details

Application: AWS DevSecOps Demo

Framework: Python Flask

Application Server: Gunicorn

## Application Endpoints

| Endpoint | Description |
|----------|-------------|
| /        | Application information |
| /health  | Application health status |

## Testing

Install development dependencies:

pip install -r requirements-dev.txt

Run unit tests:

pytest -v

Generate coverage report:

pytest --cov=app --cov-report=term-missing \
--cov-report=xml:coverage.xml

## Project Documentation

Lesson-wise implementation notes are maintained
inside the docs directory.

## AWS Region

ap-south-1 (Mumbai)

## Purpose

To demonstrate automated code quality checks,
security scanning, continuous integration,
continuous deployment and Blue/Green deployment
using AWS services.
