#!/usr/bin/env python3

"""
PostgreSQL Health Report Generator
Generates automated health reports from monitoring metrics
"""

import os
import json
import datetime
import requests
import psycopg2
from jinja2 import Template
import smtplib
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from email.mime.base import MIMEBase
from email import encoders
import schedule
import time

class HealthReportGenerator:
    def __init__(self):
        self.prometheus_url = os.getenv('PROMETHEUS_URL', 'http://localhost:9090')
        self.grafana_url = os.getenv('GRAFANA_URL', 'http://localhost:3000')
        self.db_url = os.getenv('DATABASE_URL', 'postgresql://postgres:Fandom123%40@74.208.234.121:6432/postgres')

    def query_prometheus(self, query):
        """Query Prometheus for metrics"""
        try:
            response = requests.get(
                f"{self.prometheus_url}/api/v1/query",
                params={'query': query}
            )
            if response.status_code == 200:
                data = response.json()
                if data['status'] == 'success' and data['data']['result']:
                    return data['data']['result'][0]['value'][1]
            return None
        except Exception as e:
            print(f"Error querying Prometheus: {e}")
            return None

    def query_database(self, query):
        """Execute query on PostgreSQL database"""
        try:
            conn = psycopg2.connect(self.db_url.replace('%40', '@'))
            cur = conn.cursor()
            cur.execute(query)
            result = cur.fetchall()
            cur.close()
            conn.close()
            return result
        except Exception as e:
            print(f"Error querying database: {e}")
            return []

    def collect_metrics(self):
        """Collect all metrics for the report"""
        metrics = {
            'timestamp': datetime.datetime.now().isoformat(),
            'database': {},
            'performance': {},
            'connections': {},
            'queries': {},
            'issues': []
        }

        # Database metrics
        metrics['database']['status'] = self.query_prometheus('pg_up')
        metrics['database']['size'] = self.query_prometheus('sum(pg_database_size_bytes)')
        metrics['database']['databases'] = self.query_prometheus('count(pg_database_size_bytes)')

        # Performance metrics
        metrics['performance']['cache_hit_ratio'] = self.query_prometheus(
            'sum(pg_stat_database_blks_hit) / (sum(pg_stat_database_blks_hit) + sum(pg_stat_database_blks_read)) * 100'
        )
        metrics['performance']['transactions_per_second'] = self.query_prometheus(
            'sum(rate(pg_stat_database_xact_commit[5m])) + sum(rate(pg_stat_database_xact_rollback[5m]))'
        )
        metrics['performance']['avg_query_time'] = self.query_prometheus(
            'avg(pg_stat_statements_mean_exec_time_seconds * 1000)'
        )

        # Connection metrics
        metrics['connections']['total'] = self.query_prometheus('sum(pg_stat_database_numbackends)')
        metrics['connections']['active'] = self.query_prometheus('sum(pg_stat_activity_count{state="active"})')
        metrics['connections']['idle'] = self.query_prometheus('sum(pg_stat_activity_count{state="idle"})')
        metrics['connections']['usage_percent'] = self.query_prometheus(
            '(sum(pg_stat_database_numbackends) / sum(pg_settings_max_connections)) * 100'
        )

        # Query analysis
        slow_queries = self.query_database("""
            SELECT query, calls, mean_exec_time
            FROM pg_stat_statements
            WHERE mean_exec_time > 1000
            ORDER BY mean_exec_time DESC
            LIMIT 5
        """)
        metrics['queries']['slow_queries'] = slow_queries

        # Identify issues
        if metrics['database']['status'] == '0':
            metrics['issues'].append({'severity': 'CRITICAL', 'message': 'Database is DOWN'})

        if float(metrics['connections']['usage_percent'] or 0) > 80:
            metrics['issues'].append({'severity': 'WARNING', 'message': f"High connection usage: {metrics['connections']['usage_percent']}%"})

        if float(metrics['performance']['cache_hit_ratio'] or 100) < 90:
            metrics['issues'].append({'severity': 'WARNING', 'message': f"Low cache hit ratio: {metrics['performance']['cache_hit_ratio']}%"})

        # Check for table bloat
        bloated_tables = self.query_database("""
            SELECT schemaname, tablename, n_dead_tup
            FROM pg_stat_user_tables
            WHERE n_dead_tup > 10000
            ORDER BY n_dead_tup DESC
            LIMIT 5
        """)
        if bloated_tables:
            metrics['issues'].append({'severity': 'INFO', 'message': f"Tables with high dead tuples: {len(bloated_tables)}"})

        metrics['queries']['bloated_tables'] = bloated_tables

        return metrics

    def generate_html_report(self, metrics):
        """Generate HTML report from metrics"""
        template = Template("""
<!DOCTYPE html>
<html>
<head>
    <title>PostgreSQL Health Report</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; background-color: #f5f5f5; }
        .header { background-color: #2c3e50; color: white; padding: 20px; border-radius: 5px; }
        .section { background-color: white; margin: 20px 0; padding: 20px; border-radius: 5px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        .metric { display: inline-block; margin: 10px 20px; }
        .metric-value { font-size: 24px; font-weight: bold; color: #3498db; }
        .metric-label { color: #7f8c8d; }
        .issue { padding: 10px; margin: 10px 0; border-radius: 5px; }
        .issue.CRITICAL { background-color: #e74c3c; color: white; }
        .issue.WARNING { background-color: #f39c12; color: white; }
        .issue.INFO { background-color: #3498db; color: white; }
        table { width: 100%; border-collapse: collapse; }
        th, td { padding: 10px; text-align: left; border-bottom: 1px solid #ecf0f1; }
        th { background-color: #34495e; color: white; }
        .status-up { color: #27ae60; font-weight: bold; }
        .status-down { color: #e74c3c; font-weight: bold; }
    </style>
</head>
<body>
    <div class="header">
        <h1>PostgreSQL Health Report</h1>
        <p>Generated: {{ timestamp }}</p>
    </div>

    <div class="section">
        <h2>Database Status</h2>
        <div class="metric">
            <div class="metric-label">Status</div>
            <div class="metric-value {% if database.status == '1' %}status-up{% else %}status-down{% endif %}">
                {% if database.status == '1' %}UP{% else %}DOWN{% endif %}
            </div>
        </div>
        <div class="metric">
            <div class="metric-label">Total Size</div>
            <div class="metric-value">{{ (database.size|float / 1073741824)|round(2) }} GB</div>
        </div>
        <div class="metric">
            <div class="metric-label">Databases</div>
            <div class="metric-value">{{ database.databases }}</div>
        </div>
    </div>

    <div class="section">
        <h2>Performance Metrics</h2>
        <div class="metric">
            <div class="metric-label">Cache Hit Ratio</div>
            <div class="metric-value">{{ (performance.cache_hit_ratio|float)|round(2) }}%</div>
        </div>
        <div class="metric">
            <div class="metric-label">Transactions/sec</div>
            <div class="metric-value">{{ (performance.transactions_per_second|float)|round(2) }}</div>
        </div>
        <div class="metric">
            <div class="metric-label">Avg Query Time</div>
            <div class="metric-value">{{ (performance.avg_query_time|float)|round(2) }} ms</div>
        </div>
    </div>

    <div class="section">
        <h2>Connection Statistics</h2>
        <div class="metric">
            <div class="metric-label">Total Connections</div>
            <div class="metric-value">{{ connections.total }}</div>
        </div>
        <div class="metric">
            <div class="metric-label">Active</div>
            <div class="metric-value">{{ connections.active }}</div>
        </div>
        <div class="metric">
            <div class="metric-label">Idle</div>
            <div class="metric-value">{{ connections.idle }}</div>
        </div>
        <div class="metric">
            <div class="metric-label">Usage</div>
            <div class="metric-value">{{ (connections.usage_percent|float)|round(2) }}%</div>
        </div>
    </div>

    {% if issues %}
    <div class="section">
        <h2>Issues & Alerts</h2>
        {% for issue in issues %}
        <div class="issue {{ issue.severity }}">
            <strong>{{ issue.severity }}:</strong> {{ issue.message }}
        </div>
        {% endfor %}
    </div>
    {% endif %}

    {% if queries.slow_queries %}
    <div class="section">
        <h2>Top Slow Queries</h2>
        <table>
            <tr>
                <th>Query</th>
                <th>Calls</th>
                <th>Mean Time (ms)</th>
            </tr>
            {% for query in queries.slow_queries %}
            <tr>
                <td>{{ query[0][:100] }}...</td>
                <td>{{ query[1] }}</td>
                <td>{{ query[2]|round(2) }}</td>
            </tr>
            {% endfor %}
        </table>
    </div>
    {% endif %}

    {% if queries.bloated_tables %}
    <div class="section">
        <h2>Tables Needing Vacuum</h2>
        <table>
            <tr>
                <th>Schema</th>
                <th>Table</th>
                <th>Dead Tuples</th>
            </tr>
            {% for table in queries.bloated_tables %}
            <tr>
                <td>{{ table[0] }}</td>
                <td>{{ table[1] }}</td>
                <td>{{ table[2] }}</td>
            </tr>
            {% endfor %}
        </table>
    </div>
    {% endif %}
</body>
</html>
        """)

        return template.render(**metrics)

    def save_report(self, html_content, filename=None):
        """Save report to file"""
        if not filename:
            timestamp = datetime.datetime.now().strftime('%Y%m%d_%H%M%S')
            filename = f"health_report_{timestamp}.html"

        report_path = f"/reports/{filename}"
        with open(report_path, 'w') as f:
            f.write(html_content)

        return report_path

    def send_email_report(self, html_content, recipients):
        """Send report via email"""
        msg = MIMEMultipart('alternative')
        msg['Subject'] = f"PostgreSQL Health Report - {datetime.datetime.now().strftime('%Y-%m-%d')}"
        msg['From'] = os.getenv('SMTP_FROM', 'monitoring@example.com')
        msg['To'] = ', '.join(recipients)

        msg.attach(MIMEText(html_content, 'html'))

        try:
            smtp_server = os.getenv('SMTP_SERVER', 'localhost')
            smtp_port = int(os.getenv('SMTP_PORT', '587'))
            smtp_user = os.getenv('SMTP_USER', '')
            smtp_pass = os.getenv('SMTP_PASS', '')

            server = smtplib.SMTP(smtp_server, smtp_port)
            if smtp_user and smtp_pass:
                server.starttls()
                server.login(smtp_user, smtp_pass)

            server.send_message(msg)
            server.quit()
            print(f"Report sent to {recipients}")
        except Exception as e:
            print(f"Failed to send email: {e}")

    def generate_report(self):
        """Main method to generate and distribute report"""
        print(f"Generating health report at {datetime.datetime.now()}")

        metrics = self.collect_metrics()
        html_content = self.generate_html_report(metrics)

        # Save report
        report_path = self.save_report(html_content)
        print(f"Report saved to {report_path}")

        # Send via email if configured
        recipients = os.getenv('REPORT_RECIPIENTS', '').split(',')
        if recipients and recipients[0]:
            self.send_email_report(html_content, recipients)

        return report_path

def main():
    generator = HealthReportGenerator()

    # Generate immediate report
    generator.generate_report()

    # Schedule regular reports
    schedule_time = os.getenv('REPORT_SCHEDULE', '08:00')
    schedule.every().day.at(schedule_time).do(generator.generate_report)

    print(f"Report generator started. Scheduled daily at {schedule_time}")

    while True:
        schedule.run_pending()
        time.sleep(60)

if __name__ == "__main__":
    main()