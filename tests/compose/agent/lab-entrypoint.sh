#!/bin/sh
# Agent container startup: give the MCP server its ssh identity for the routers,
# then a data path into the lab (r1 is the gateway for both the customer
# prefixes and the link subnets, while the default route keeps internet access
# and the management network keeps DNS).
set -eu

if [ -f /keys/id_ed25519 ]; then
    install -d -m 700 /root/.ssh
    install -m 600 /keys/id_ed25519 /root/.ssh/id_ed25519
    cat >/root/.ssh/config <<'EOF'
Host r1 r2 r3 r4 r5
    User birdmcp
    IdentityFile /root/.ssh/id_ed25519
    IdentitiesOnly yes
    StrictHostKeyChecking accept-new
    UserKnownHostsFile /root/.ssh/known_hosts
EOF
    chmod 600 /root/.ssh/config
fi

ip route replace 10.10.0.0/16 via 10.10.1.2 2>/dev/null || true
ip route replace 10.0.0.0/16 via 10.10.1.2 2>/dev/null || true

exec /usr/bin/tini -- opencode "$@"
