#!/bin/bash

set -e

echo "Preparing deployment environment"

mkdir -p /opt/aws-devsecops

dnf install python3 python3-pip -y

echo "Deployment environment prepared"
