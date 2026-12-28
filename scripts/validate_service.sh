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
