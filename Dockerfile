ARG PASEO_VERSION=latest
FROM ghcr.io/getpaseo/paseo:${PASEO_VERSION}

USER root

# 1. System package manager (apt): foundational OS packages & classic utilities
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        python3 \
        sqlite3 \
        tree \
    && rm -rf /var/lib/apt/lists/*

# 2. User-writable persistent tool & agent CLI paths under $HOME (/home/paseo)
# Keep mise shims after system PATH so /usr/bin/sg is not shadowed by ast-grep's sg.
ENV NPM_CONFIG_PREFIX=/home/paseo/.local/npm-global \
    PATH="/home/paseo/.local/bin:/home/paseo/.local/npm-global/bin:${PATH}:/home/paseo/.local/share/mise/shims"

COPY --chmod=0644 docker/paseo-path.sh /etc/profile.d/paseo-path.sh
COPY --chmod=0644 docker/mise.default.toml /etc/paseo/mise.default.toml
COPY --chmod=0755 docker/bootstrap-home-tools.sh /usr/local/bin/paseo-bootstrap-home-tools
COPY --chmod=0755 docker/entrypoint.sh /usr/local/bin/paseo-custom-entrypoint

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/paseo-custom-entrypoint"]
