global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin
    stats timeout 30s
    user haproxy
    group haproxy
    daemon

    # Default SSL material locations
    ca-base /etc/ssl/certs
    crt-base /etc/ssl/private

    # SSL Configuration
    ssl-default-bind-ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256
    ssl-default-bind-options ssl-min-ver TLSv1.2 no-tls-tickets

defaults
    log     global
    mode    http
    option  httplog
    option  dontlognull
    timeout connect 5000
    timeout client  50000
    timeout server  50000
    errorfile 400 /etc/haproxy/errors/400.http
    errorfile 403 /etc/haproxy/errors/403.http
    errorfile 408 /etc/haproxy/errors/408.http
    errorfile 500 /etc/haproxy/errors/500.http
    errorfile 502 /etc/haproxy/errors/502.http
    errorfile 503 /etc/haproxy/errors/503.http
    errorfile 504 /etc/haproxy/errors/504.http

# ================================================
# Statistics Dashboard
# ================================================
frontend stats
    bind *:8404
    stats enable
    stats uri /stats
    stats refresh 5s
    stats auth admin:{{ haproxy_stats_password | default('HaproxyStats2025!') }}
    stats admin if TRUE

# ================================================
# HTTP Frontend (Port 80)
# ================================================
frontend http_front
    bind *:80
    mode http

    # Redirect HTTP to HTTPS (optional - uncomment if you want)
    # redirect scheme https code 301 if !{ ssl_fc }

    # Default backend
    default_backend grafana_backend

    # Health check endpoint
    monitor-uri /health

# ================================================
# HTTPS Frontend (Port 443)
# ================================================
frontend https_front
    bind *:443 ssl crt /etc/haproxy/certs/monitoring.pem
    mode http

    # Headers
    http-request set-header X-Forwarded-Proto https
    http-request set-header X-Forwarded-For %[src]

    # Default backend
    default_backend grafana_backend

# ================================================
# Grafana Backend (Load Balanced)
# ================================================
backend grafana_backend
    mode http
    balance roundrobin
    option httpchk GET /api/health
    http-check expect status 200

    # Server 1 (Primary - 217.154.252.167)
    server server1-grafana {{ server1_ip | default('217.154.252.167') }}:{{ server1_grafana_port | default('3000') }} check inter 5s fall 3 rise 2

    # Server 2 (Backup - 74.208.113.3)
    server server2-grafana {{ server2_ip | default('74.208.113.3') }}:{{ server2_grafana_port | default('3000') }} check inter 5s fall 3 rise 2 backup

    # Health check settings
    option forwardfor
    http-request set-header X-Forwarded-Port %[dst_port]
    http-request add-header X-Forwarded-Proto https if { ssl_fc }
