
# Use an official lightweight Python base image
FROM python:3.11-slim

# Prevent Python from creating unnecessary bytecode files
ENV PYTHONDONTWRITEBYTECODE=1

# Display Python logs immediately
ENV PYTHONUNBUFFERED=1

# Set the application working directory
WORKDIR /app

# Create a non-root user for security
RUN groupadd --system app && \
    useradd --system --gid app --home-dir /app app

# Copy dependency file first
COPY requirements.txt .

# Install application dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy Flask application source code
COPY --chown=app:app app/ ./app/

# Run the application as a non-root user
USER app

# Document the application port
EXPOSE 8000

# Container health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"]

# Start the Flask application using Gunicorn
CMD ["gunicorn", "--workers", "2", "--bind", "0.0.0.0:8000", "app:create_app()"]

