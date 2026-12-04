# FCC Container Wrapper

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/jyck613/fcc-container-wrapper?display_name=tag)](https://github.com/jyck613/fcc-container-wrapper/releases)
[![Docker](https://img.shields.io/badge/Docker-Ready-2496ED?logo=docker&logoColor=white)](Dockerfile)

Production-style container wrapper around
[Alishahryar1/free-claude-code](https://github.com/Alishahryar1/free-claude-code),
with pinned upstream builds, reproducible local startup, and clean host-side
Claude CLI integration.

[Quick Start](#install) · [Providers](#setup) · [Clients](#claude-cli-host-side) · [Integrations](#upstream-pin-management) · [Development](#release-strategy)

## Why this exists

The upstream project is excellent, but teams often need a more predictable local
runtime story:

- isolate dependencies from host Python and package state
- pin upstream source ref for reproducible builds
- keep startup, verify, and shutdown as simple scripts
- make rollback and troubleshooting obvious

## Where this is forked from

- Upstream repository:
	https://github.com/Alishahryar1/free-claude-code
- Wrapper build pin (default):
	`88a00ba0388e7658b4bfe4bb36ac66418dd5ce62`
- This repo wraps upstream runtime behavior and does not modify upstream code in
	place.

## What it does

- builds a local Docker image from a pinned upstream commit
- runs `fcc-server` at `http://127.0.0.1:18082`
- routes through the existing OmniRoute gateway via `.env.container`
- provides health and auth verification with one command

## Why this architecture

- **Reproducibility**: image build is pinned to a known upstream ref
- **Isolation**: host Node/Claude workflow stays separate from Python runtime
- **Operational clarity**: explicit start, stop, and verify scripts
- **Safer publishing**: wrapper can evolve independently from upstream internals

## Install

### Prerequisites

- Docker Engine (with daemon running)
- Bash shell
- A running OmniRoute Docker container named `omniroute` on `hermes-net`

`./start.sh` checks this dependency before it builds FCC. It starts an existing
stopped OmniRoute container, but does not create one because OmniRoute owns the
persisted provider credentials and routing configuration. On this host, start
it through `/vm-dn/hermes/run-hermes.sh`.

### Clone

```bash
git clone https://github.com/<your-org-or-user>/fcc-container-wrapper.git
cd fcc-container-wrapper
```

## Setup

1. Create runtime env file:

```bash
cp .env.container.example .env.container
```

2. The default `.env.container` routes through OmniRoute using
	`lmstudio/auto/best-coding`. The wrapper joins `hermes-net`, where OmniRoute
	is available as `http://omniroute:20128/v1`.

3. Choose the OmniRoute model or combo in `MODEL`, and keep
	`ANTHROPIC_AUTH_TOKEN` for local proxy auth. `auto/best-coding` lets
	OmniRoute select any eligible provider; it does not force GitHub Copilot.
	To require Copilot, set an explicit model such as
	`MODEL=lmstudio/github/claude-opus-4.8`.

OmniRoute owns upstream provider authentication and routing. This host already
has its GitHub Copilot connection configured, so FCC does not need a separate
Copilot credential. A Claude Code startup banner is client-side metadata; use
OmniRoute request logs or dashboard telemetry to identify the provider that
actually served a request.

## Use

### Start

```bash
./start.sh
```

The command starts FCC, waits for its authenticated health check, then launches
the host Claude Code CLI through the local proxy. Pass normal Claude Code
arguments directly, for example `./start.sh --resume`.

By default, `start.sh` skips `docker build` when an existing local image already
matches the configured `UPSTREAM_REPO` and `UPSTREAM_REF` labels. This keeps
restarts fast on VM hosts.

Force a rebuild when needed:

```bash
FORCE_BUILD=1 ./start.sh
```

For server-only startup in automation, use:

```bash
FCC_LAUNCH_CLAUDE=0 ./start.sh
```

Set `OMNIROUTE_CONTAINER_NAME` or `OMNIROUTE_NETWORK` before the command when
your OmniRoute deployment uses different names.

### Verify

```bash
./verify.sh
```

Expected healthy response:

```json
{"status":"ok","provider":"lmstudio","model":"lmstudio/..."}
```

### Stop

```bash
./stop.sh
```

## Claude CLI (host-side)

`start.sh` configures Claude Code automatically. To launch it manually, point
the host CLI at the local proxy:

```bash
export ANTHROPIC_BASE_URL=http://127.0.0.1:18082
export ANTHROPIC_AUTH_TOKEN=freecc
claude
```

## Upstream pin management

Override upstream source and ref at build time:

```bash
UPSTREAM_REPO=https://github.com/Alishahryar1/free-claude-code.git \
UPSTREAM_REF=<commit-or-tag> \
./start.sh
```

## Release strategy

- SemVer tags for wrapper: `v0.1.0`, `v0.1.1`, `v0.2.0`, ...
- release notes include upstream ref, changes, and migration notes
- no secrets in repo; use `.env.container.example` only

## Folder structure

```text
fcc-container-wrapper/
|- Dockerfile
|- docker-compose.yml
|- start.sh
|- stop.sh
|- verify.sh
|- .env.container.example
|- docs/
|  |- ARCHITECTURE.md
|  |- PROVENANCE.md
|  |- RELEASE.md
|- README.md
|- CHANGELOG.md
|- SECURITY.md
|- CONTRIBUTING.md
```
