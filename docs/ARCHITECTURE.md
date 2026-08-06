# Architecture

## High-level flow

1. `start.sh` starts the host Claude Code CLI.
2. Claude Code points to the local wrapper proxy at `127.0.0.1:18082`.
3. Wrapper container runs upstream `fcc-server`.
4. Upstream sends Anthropic-compatible requests to OmniRoute on `hermes-net`.
5. OmniRoute resolves the configured model or combo to a provider and applies
  that provider's credentials.

## Host-side Claude CLI setup

Claude Code runs on the host (not inside the container) and is pointed at the
proxy via environment variables:

```bash
export ANTHROPIC_BASE_URL=http://127.0.0.1:18082
export ANTHROPIC_AUTH_TOKEN=freecc   # value of ANTHROPIC_AUTH_TOKEN in .env.container
claude
```

`start.sh` performs this setup automatically after its health check. Run
`claude` manually only when you deliberately need a separate client process.

## Model routing

`MODEL` is read by FCC and is forwarded through its configurable `lmstudio`
adapter to OmniRoute. The adapter name identifies FCC's compatible transport;
it does not mean LM Studio is the upstream provider.

The default `lmstudio/auto/best-coding` is an OmniRoute auto-combo. It can
select any eligible configured provider. On this host its last-known-good route
currently selects `opencode/big-pickle`, even though GitHub Copilot is also
authenticated. To require Copilot, choose an explicit provider model instead:

```env
MODEL=lmstudio/github/claude-opus-4.8
```

The model name and billing label shown in Claude Code's startup UI are
client-side metadata, not a record of OmniRoute's final selection. Inspect
OmniRoute request logs or dashboard telemetry for the served provider and
model.

## Components

- `Dockerfile`: multi-stage build producing the runtime image from a pinned
  upstream ref. A builder stage clones upstream and resolves dependencies; the
  runtime stage carries only Python plus the prepared app and virtualenv.
- `start.sh`: builds image and launches container.
- `verify.sh`: checks authenticated health endpoint.
- `.env.container`: runtime routing model and proxy auth settings. The default
  forwards the `auto/best-coding` combo through OmniRoute at
  `http://omniroute:20128/v1` using FCC's configurable `lmstudio` adapter.

## Security boundaries

- Admin UI is local-only inside container.
- Proxy auth token protects external API routes.
- Secrets are runtime-only via `.env.container`.
- Provider credentials and OAuth state remain in OmniRoute's persistent volume;
  FCC does not receive the GitHub Copilot token.

## Design tradeoffs

- Building from upstream at a pinned ref favors reproducibility over fastest
  local rebuild; Docker layer caching keeps rebuilds fast when the pin is
  unchanged.
- The multi-stage build keeps build tooling (`git`, `uv`) and dev dependencies
  out of the runtime image, trading a slightly more complex `Dockerfile` for a
  smaller, cleaner runtime (~244 MB).
- Wrapper-only scope reduces merge friction with upstream updates.
