#!/bin/bash

set -e

echo "Stopping AWS DevSecOps Flask application"

if systemctl is-active --quiet aws-devsecops-app; then
    systemctl stop aws-devsecops-app
fi

echo "Application stopped"
