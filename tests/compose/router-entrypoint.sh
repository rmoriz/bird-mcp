#!/bin/sh
# Router container startup: install the lab's ssh key for the unprivileged
# birdmcp user, make the managed route include writable for it, run sshd so
# bird-mcp can reach this router, then hand PID 1 to BIRD (which stays root).
set -eu

install -d -m 700 -o birdmcp -g birdmcp /home/birdmcp/.ssh
if [ -f /keys/id_ed25519.pub ]; then
    install -m 600 -o birdmcp -g birdmcp \
        /keys/id_ed25519.pub /home/birdmcp/.ssh/authorized_keys
fi

# bird_routes_edit creates a temp file and renames it into place as birdmcp;
# BIRD (root) keeps reading the result.
chown -R root:birdmcp /etc/bird/state 2>/dev/null || true
chmod 2775 /etc/bird/state 2>/dev/null || true
find /etc/bird/state -type f -exec chmod 0644 {} + 2>/dev/null || true

mkdir -p /run/sshd
/usr/sbin/sshd

# The default route would point at the docker bridge; the lab routes by BIRD.
ip route del default 2>/dev/null || true

exec bird "$@"
