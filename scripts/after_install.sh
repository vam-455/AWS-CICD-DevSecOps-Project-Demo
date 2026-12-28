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
