
# Lesson 8 – AWS CodeDeploy EC2 Application Deployment

## 1. Objective

Configure AWS CodeDeploy to deploy a Flask application from an Amazon S3 revision package to an Amazon EC2 instance.

The deployment uses:
- AWS CodeDeploy
- Amazon EC2
- Amazon S3
- Nginx
- Gunicorn
- Flask
- Python virtual environment
- systemd

## 2. AWS Resources

| Resource | Name |
|---|---|
| AWS Region | ap-south-1 |
| CodeDeploy application | devsecops-ec2-app |
| Deployment group | devsecops-ec2-deployment-group |
| Service role | devsecops-codedeploy-ec2-role |
| EC2 instance role | devsecops-ec2-codedeploy-instance-role |
| Artifact bucket | aws-devsecops-artifacts-559148370687-ap-south-1 |

## 3. Application Directory Structure

```text
AWS-CICD-DevSecOps-Project-Demo/
│
├── app/
│   ├── __init__.py
│   └── routes.py
│
├── scripts/
│   ├── application_stop.sh
│   ├── before_install.sh
│   ├── after_install.sh
│   ├── application_start.sh
│   └── validate_service.sh
│
├── appspec.yml
├── requirements.txt
└── docs/
    └── lesson-08-codedeploy-ec2.md
```

## 4. ApplicationStop Script

File: `scripts/application_stop.sh`

```bash
#!/bin/bash
set -e

echo "Stopping AWS DevSecOps Flask application"

if systemctl is-active --quiet aws-devsecops-app; then
    systemctl stop aws-devsecops-app
fi

echo "Application stopped"
```

## 5. BeforeInstall Script

File: `scripts/before_install.sh`

```bash
#!/bin/bash
set -e

echo "Preparing deployment environment"

mkdir -p /opt/aws-devsecops

dnf install python3 python3-pip curl -y

echo "Deployment environment prepared"
```

## 6. AfterInstall Script

File: `scripts/after_install.sh`

```bash
#!/bin/bash
set -e

APP_DIR="/opt/aws-devsecops/app"
VENV_DIR="/opt/aws-devsecops/venv"

echo "Installing application dependencies"

cd "$APP_DIR"

python3 -m venv "$VENV_DIR"

"$VENV_DIR/bin/pip" install --upgrade pip

"$VENV_DIR/bin/pip" install -r requirements.txt

echo "Application dependencies installed"
```

## 7. ApplicationStart Script

File: `scripts/application_start.sh`

```bash
#!/bin/bash
set -e

echo "Creating systemd service"

cat > /etc/systemd/system/aws-devsecops-app.service <<'EOF'
[Unit]
Description=AWS DevSecOps Flask Application
After=network.target

[Service]
User=root
WorkingDirectory=/opt/aws-devsecops
Environment="PATH=/opt/aws-devsecops/venv/bin"
ExecStart=/opt/aws-devsecops/venv/bin/gunicorn --workers 2 --bind 127.0.0.1:8000 'app:create_app()'
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable aws-devsecops-app
systemctl restart aws-devsecops-app

echo "Application service started"
```

## 8. ValidateService Script

File: `scripts/validate_service.sh`

```bash
#!/bin/bash
set -e

echo "Validating Flask application"

systemctl is-active --quiet aws-devsecops-app

for i in {1..10}; do
    if curl -fsS http://127.0.0.1:8000/health; then
        echo "Application health check successful"
        exit 0
    fi

    sleep 3
done

echo "Application health check failed"
exit 1
```

## 9. AppSpec Configuration

File: `appspec.yml`

```yaml
version: 0.0
os: linux

files:
  - source: app/
    destination: /opt/aws-devsecops/app/

  - source: requirements.txt
    destination: /opt/aws-devsecops/app/

  - source: scripts/
    destination: /opt/aws-devsecops/scripts/

hooks:

  ApplicationStop:
    - location: scripts/application_stop.sh
      timeout: 300
      runas: root

  BeforeInstall:
    - location: scripts/before_install.sh
      timeout: 300
      runas: root

  AfterInstall:
    - location: scripts/after_install.sh
      timeout: 600
      runas: root

  ApplicationStart:
    - location: scripts/application_start.sh
      timeout: 300
      runas: root

  ValidateService:
    - location: scripts/validate_service.sh
      timeout: 120
      runas: root
```

## 10. Nginx Reverse Proxy

Nginx forwards incoming HTTP traffic to Gunicorn on port 8000.

Configuration inside the existing port 80 server block:

```nginx
location / {
    proxy_pass http://127.0.0.1:8000;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```

Validate and reload:

```bash
sudo nginx -t
sudo systemctl reload nginx
```

## 11. Deployment Package Creation

```bash
chmod +x scripts/*.sh

rm -f AWS-CICD-DevSecOps-Project-Demo.zip

zip -r AWS-CICD-DevSecOps-Project-Demo.zip \
app scripts appspec.yml requirements.txt

unzip -l AWS-CICD-DevSecOps-Project-Demo.zip
```

## 12. Upload Deployment Revision to S3

First successful corrected revision:

```bash
aws s3 cp AWS-CICD-DevSecOps-Project-Demo.zip \
s3://aws-devsecops-artifacts-559148370687-ap-south-1/revisions/lesson8-v2.zip \
--region ap-south-1
```

Second deployment revision:

```bash
aws s3 cp AWS-CICD-DevSecOps-Project-Demo.zip \
s3://aws-devsecops-artifacts-559148370687-ap-south-1/revisions/lesson8-v3.zip \
--region ap-south-1
```

## 13. Application Verification

```bash
sudo systemctl status aws-devsecops-app

curl http://127.0.0.1:8000/health

curl http://localhost/health
```

Open the application using the deployment EC2 public IP in a browser.

## 14. Troubleshooting

CodeDeploy agent:

```bash
sudo systemctl status codedeploy-agent
sudo tail -100 /var/log/aws/codedeploy-agent/codedeploy-agent.log
```

Application service:

```bash
sudo journalctl -u aws-devsecops-app -n 100 --no-pager
```

Nginx:

```bash
sudo tail -50 /var/log/nginx/error.log
```

Deployment scripts:

```bash
sudo find /opt/codedeploy-agent/deployment-root \
-type f -name "scripts.log"
```

## 15. Key Learnings

1. AWS CodeDeploy automates application deployment to EC2.
2. S3 stores deployment revision packages.
3. AppSpec defines files and deployment lifecycle hooks.
4. Lifecycle hooks execute scripts during deployment.
5. Gunicorn runs the Flask application as a WSGI server.
6. Nginx acts as a reverse proxy.
7. systemd manages the application service.
8. ValidateService confirms application health.
9. CodeDeploy supports subsequent application deployments.
10. IAM roles provide separate permissions for deployment services and EC2 instances.

## 16. Project Architecture

GitHub application source → S3 deployment revision → AWS CodeDeploy → Deployment EC2 → Nginx → Gunicorn → Flask application.

**Lesson 8 status:** Complete only after the successful deployment and second deployment have been verified.

