# BIRD image for the compose lab. Build context is the repository root so the
# Dockerfile can copy the optional bird/ checkout and the router entrypoint;
# tests/docker/Dockerfile uses bird/ as its context for the fixture capture
# instead.
#
# The repository tracks a bird.gitkeep marker next to the gitignored bird/
# checkout. COPY cannot tolerate a missing source, so the glob always matches at
# least the marker; when no checkout is present the build clones the pinned tag
# itself and a fresh clone can `docker compose up` without preparing anything.
#
# Every router also runs sshd: bird-mcp reaches it with `transport = "ssh"` and
# runs birdc against the local control socket, so the agent needs no shared
# filesystem.

FROM debian:trixie-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends \
    autoconf autoconf-archive bison build-essential ca-certificates flex git \
    libncurses-dev libreadline-dev pkg-config \
    && rm -rf /var/lib/apt/lists/*
COPY bird* /src/
ARG BIRD_REF=v3.4.0
RUN if [ ! -f /src/configure.ac ]; then \
        git clone --depth 1 --branch "$BIRD_REF" \
            https://gitlab.nic.cz/labs/bird /tmp/bird \
        && cp -a /tmp/bird/. /src/ \
        && rm -rf /tmp/bird /src/bird.gitkeep; \
    fi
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
