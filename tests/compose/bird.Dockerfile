# BIRD image for the compose lab. Build context is the repository root so the
# Dockerfile can copy the bird/ checkout and the router entrypoint;
# tests/docker/Dockerfile uses bird/ as its context for the fixture capture
# instead.
#
# Every router also runs sshd: bird-mcp reaches it with `transport = "ssh"` and
# runs birdc against the local control socket, so the agent needs no shared
# filesystem.

FROM debian:trixie-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends \
    autoconf autoconf-archive bison build-essential ca-certificates flex \
    libncurses-dev libreadline-dev pkg-config \
    && rm -rf /var/lib/apt/lists/*
COPY bird /src
WORKDIR /src
RUN autoreconf -i \
    && ./configure --prefix=/usr/local --sysconfdir=/etc/bird \
    && make -j"$(nproc)" \
    && make install DESTDIR=/out

FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    iproute2 iputils-ping libreadline8 openssh-server sudo tini \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /out/ /
RUN mkdir -p /run/bird /run/sshd /etc/bird && ssh-keygen -A

# bird-mcp logs in as an unprivileged user. BIRD keeps running as root (kernel
# protocol, control socket), so the wrapper is the only way to birdc: sudo is
# limited to that one binary, file access uses plain group permissions.
RUN groupadd -r birdmcp \
    && useradd -r -g birdmcp -m -s /bin/sh birdmcp \
    && printf '#!/bin/sh\nexec sudo -n /usr/local/sbin/birdc "$@"\n' > /usr/local/bin/birdc \
    && chmod 0755 /usr/local/bin/birdc \
    && printf 'birdmcp ALL=(root) NOPASSWD: /usr/local/sbin/birdc\n' > /etc/sudoers.d/bird-mcp \
    && chmod 0440 /etc/sudoers.d/bird-mcp \
    && visudo -cf /etc/sudoers.d/bird-mcp

RUN printf 'PermitRootLogin no\nPasswordAuthentication no\nKbdInteractiveAuthentication no\nAllowUsers birdmcp\n' \
    > /etc/ssh/sshd_config.d/10-bird-mcp.conf

COPY tests/compose/router-entrypoint.sh /usr/local/bin/router-entrypoint.sh
RUN chmod +x /usr/local/bin/router-entrypoint.sh
ENTRYPOINT ["/usr/local/bin/router-entrypoint.sh"]
CMD ["-f", "-c", "/etc/bird/bird.conf", "-s", "/run/bird/bird.ctl"]
