# syntax=docker/dockerfile:1

# Pinned upstream source for reproducible builds.
ARG UPSTREAM_REPO=https://github.com/Alishahryar1/free-claude-code.git
ARG UPSTREAM_REF=88a00ba0388e7658b4bfe4bb36ac66418dd5ce62
ARG UV_VERSION=0.12.3

# ----------------------------------------------------------------------------
# Builder stage: clone upstream and resolve dependencies. None of the build
# tooling (git, uv, pip caches) is carried into the final image.
# ----------------------------------------------------------------------------
FROM python:3.14-slim AS builder

ARG UPSTREAM_REPO
ARG UPSTREAM_REF
ARG UV_VERSION

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=never \
    UV_COMPILE_BYTECODE=0 \
    DEBIAN_FRONTEND=noninteractive \
    PIP_ROOT_USER_ACTION=ignore

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

RUN PIP_DISABLE_PIP_VERSION_CHECK=1 pip install --no-cache-dir "uv==${UV_VERSION}"

WORKDIR /app

# Pull upstream source at a pinned ref.
# Fast path uses GitHub's archive endpoint, avoiding heavy git install.
RUN set -eu; \
        case "${UPSTREAM_REPO}" in \
            https://github.com/*) \
                repo_path="${UPSTREAM_REPO#https://github.com/}"; \
                repo_path="${repo_path%.git}"; \
                curl -fsSL "https://codeload.github.com/${repo_path}/tar.gz/${UPSTREAM_REF}" \
                    | tar -xz --strip-components=1 -C /app; \
                ;; \
            *) \
                apt-get update; \
                apt-get install -y --no-install-recommends git; \
                git clone "${UPSTREAM_REPO}" /app; \
                git -C /app checkout "${UPSTREAM_REF}"; \
                rm -rf /app/.git; \
                rm -rf /var/lib/apt/lists/*; \
                ;; \
        esac

# Install only runtime dependencies (no dev group) into /app/.venv,
# reusing the base image's system Python instead of a managed download.
RUN uv sync --frozen --no-dev --no-cache --python /usr/local/bin/python

# ----------------------------------------------------------------------------
# Runtime stage: minimal image with just Python and the prepared app + venv.
# ----------------------------------------------------------------------------
FROM python:3.14-slim AS runtime

ARG UPSTREAM_REPO
ARG UPSTREAM_REF

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/app/.venv/bin:$PATH"

LABEL org.opencontainers.image.source="${UPSTREAM_REPO}" \
    org.opencontainers.image.revision="${UPSTREAM_REF}"

# Copy the fully prepared application (source + resolved virtualenv).
COPY --from=builder /app /app

WORKDIR /app

EXPOSE 8082

CMD ["fcc-server"]
