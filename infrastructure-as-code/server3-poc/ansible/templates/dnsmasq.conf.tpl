# dnsmasq configuration for monitoring infrastructure
# Local DNS server for *.local domains

# Listen on all interfaces
listen-address=0.0.0.0

# Don't read /etc/resolv.conf
no-resolv

# Don't read /etc/hosts
no-hosts

# Upstream DNS servers (Google DNS + Cloudflare)
server=8.8.8.8
server=8.8.4.4
server=1.1.1.1

# Local domain
domain={{ dns_domain | default('monitoring.local') }}
local=/{{ dns_domain | default('monitoring.local') }}/

# DNS records for monitoring infrastructure
address=/monitoring.local/{{ ansible_host }}
address=/grafana.local/{{ ansible_host }}
address=/server1.fandom.local/{{ server1_ip | default('217.154.252.167') }}
address=/server2.fandom.local/{{ server2_ip | default('74.208.113.3') }}
address=/server3.fandom.local/{{ ansible_host }}

# Cache settings
cache-size=1000

# Don't forward queries for local domains
local=/local/

# Log queries (optional - uncomment for debugging)
# log-queries
# log-facility=/var/log/dnsmasq.log

# DHCP is disabled (we're only using DNS)
no-dhcp-interface=

# Interface binding
# bind-interfaces

# Increase DNS packet size for DNSSEC
edns-packet-max=1232
