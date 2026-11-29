# OpenCode container for the BIRD MCP lab.
#
# Build context is the repository root (it needs src/). The agent is a remote
# operator: it holds the ssh key for the routers and talks to their BIRD
# daemons through `transport = "ssh"`, so it carries no BIRD binary and no
# router config. OpenCode is installed with the official v2 installer.

FROM rust:1.100-trixie AS mcp
WORKDIR /src
COPY Cargo.toml Cargo.lock rust-toolchain.toml ./
COPY src ./src
RUN cargo build --release --locked

FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    bash ca-certificates curl dnsutils ethtool fping git iperf3 iproute2 \
    iputils-arping iputils-ping iputils-tracepath jq less \
    mtr nano netbase netcat-openbsd openssh-client socat tcpdump tini \
    traceroute whois \
    && rm -rf /var/lib/apt/lists/*

COPY --from=mcp /src/target/release/bird-mcp /usr/local/bin/bird-mcp

# Official installer; drops the binary in /root/.opencode/bin.
RUN curl -fsSL https://opencode.ai/v2/install | bash -s -- --no-modify-path \
    && ln -sf /root/.opencode/bin/opencode /usr/local/bin/opencode \
    && opencode --version

RUN mkdir -p /workspace /opt/bird-mcp
COPY tests/compose/agent/lab-entrypoint.sh /usr/local/bin/lab-entrypoint.sh
RUN chmod +x /usr/local/bin/lab-entrypoint.sh
WORKDIR /workspace

ENTRYPOINT ["/usr/local/bin/lab-entrypoint.sh"]
