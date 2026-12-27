# Lesson 7 – EC2 Deployment Setup: Nginx and CodeDeploy Agent

## 1. Objective

The objective of this lesson was to prepare the deployment EC2 instance for application deployment using AWS CodeDeploy.

The deployment instance was configured with Nginx and the AWS CodeDeploy agent.

## 2. Infrastructure Details

- AWS Region: ap-south-1 (Mumbai)
- Operating System: Amazon Linux 2023
- Instance Role: devsecops-ec2-codedeploy-instance-role
- Web Server: Nginx
- Deployment Service: AWS CodeDeploy Agent
- HTTP Port: 80
- HTTPS Port: 443 (outbound AWS service communication)

## 3. IAM Configuration

Created and attached the IAM policy:

`DevSecOpsCodeDeployInstanceS3ReadPolicy`

The policy provides restricted S3 read access to the regional CodeDeploy resource-kit bucket.

The deployment artifact bucket permissions will be added when the artifact bucket is created.

## 4. Nginx Installation

Updated the system packages and installed Nginx.

Commands:

```bash
sudo dnf update -y
sudo dnf install nginx -y
sudo systemctl start nginx
sudo systemctl enable nginx
sudo systemctl status nginx
```

Verified Nginx using:

```bash
nginx -v
curl -I http://localhost
```

## 5. Security Group Configuration

Configured the deployment EC2 security group with:

| Type | Port | Source |
|---|---|---|
| SSH | 22 | My public IP |
| HTTP | 80 | My public IP |

Outbound HTTPS port 443 was allowed for AWS service communication.

## 6. CodeDeploy Agent Installation

Installed wget and downloaded the AWS CodeDeploy agent 2.x installation script from the Mumbai regional resource-kit bucket.

Commands:

```bash
sudo dnf install wget -y
cd /tmp

wget https://aws-codedeploy-ap-south-1.s3.ap-south-1.amazonaws.com/latestv2/install

chmod +x ./install
sudo ./install auto
```

Enabled and started the CodeDeploy agent:

```bash
sudo systemctl enable codedeploy-agent
sudo systemctl start codedeploy-agent
sudo systemctl status codedeploy-agent
```

Verified its version:

```bash
sudo /opt/codedeploy-agent/bin/codedeploy-agent --version
```

## 7. Nginx Test Page

Created a temporary HTML test page under:

`/usr/share/nginx/html/index.html`

Verified the page using:

```bash
curl http://localhost
```

Also tested the page through the deployment EC2 public IPv4 address.

## 8. CodeDeploy Agent Logs

Checked the agent logs using:

```bash
sudo tail -n 50 /var/log/aws/codedeploy-agent/codedeploy-agent.log
```

## 9. Outcome

The deployment EC2 instance was prepared with Nginx and the AWS CodeDeploy agent.

The instance is ready for the next stage, where the Flask application will be packaged and deployed using AWS CodeDeploy.

**Note:** This lesson prepares the deployment instance. Actual Flask application deployment will be implemented in Lesson 8.
