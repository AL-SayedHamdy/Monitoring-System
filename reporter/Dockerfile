FROM python:3.11-slim

WORKDIR /app

# Install dependencies
RUN pip install --no-cache-dir \
    psycopg2-binary \
    requests \
    jinja2 \
    schedule

# Create reports directory
RUN mkdir -p /reports

# Copy the report generator
COPY health-report-generator.py /app/

# Make it executable
RUN chmod +x /app/health-report-generator.py

# Run the report generator
CMD ["python", "/app/health-report-generator.py"]