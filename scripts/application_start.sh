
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

