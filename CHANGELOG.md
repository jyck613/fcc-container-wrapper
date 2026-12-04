# Changelog

All notable changes to this wrapper project will be documented in this file.

The format follows Keep a Changelog and Semantic Versioning.

## [Unreleased]

### Added
- OmniRoute dependency validation before FCC starts. The wrapper requires the
  existing `omniroute` container to be running, healthy when it has a Docker
  healthcheck, and connected to the configured Docker network.
- Automatic host Claude Code launch after FCC passes its authenticated health
  check. Set `FCC_LAUNCH_CLAUDE=0` for container-only startup.

### Changed
- Reworked the container build into a multi-stage `Dockerfile`, shrinking the
  runtime image from ~545 MB to ~244 MB. Build tooling (`git`, `curl`, `uv`) is
  now confined to a builder stage, runtime dependencies are installed without the
  dev group (`uv sync --no-dev`), the base image's system Python is reused instead
  of downloading a managed interpreter, and the duplicate source copy plus cloned
  `.git` history are dropped from the final image.
- Routed FCC through OmniRoute on `hermes-net`. The default
  `auto/best-coding` policy can select any eligible provider; an explicit
  `github/...` model is required to force GitHub Copilot.

## [0.1.1] - 2026-06-24

### Changed
- Bumped default `UPSTREAM_REF` from `9a2c5fbeb90c79cd0139a4044e05fee7d1ba056a` to `88a00ba0388e7658b4bfe4bb36ac66418dd5ce62`.

## [0.1.0] - 2026-06-01

### Added
- Initial public wrapper release.
- Reproducible containerized runtime around upstream free-claude-code.
- Host-side Claude CLI proxy integration guidance.
