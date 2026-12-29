# OCI arm64 tenant deployment

Before starting, ensure the OCI host has `BWS_ACCESS_TOKEN`,
`OMB_BWS_LOAD_KEYS_SECRET_ID`, and the chezmoi-rendered
`~/.agents/keys/load-keys.sh`. The latter loads the engine credentials from
Bitwarden Secrets at launch.

Run this command from the root of a fresh checkout on the OCI host:

```sh
export OMB_DATA_DIR="$HOME/.openmausbot"
deploy/omb/up.sh
```

The launcher renders a restrictive, short-lived Compose environment file from
the loaded credentials, pulls the published arm64 image, and removes that file
when Compose returns. Set `OMB_BUILD=1` to rebuild the image locally from the
checkout instead.

The default image is
`ghcr.io/phillias/openmausbot-firstmate:latest`, published by the repository's
GitHub Actions workflow for pushes to `main` and version tags. Local builds use
the repository `Dockerfile` for the host architecture and pass the Claude Code
and Codex packages through the `ENGINES` build arg. Set `ENGINES` before
starting with `OMB_BUILD=1` to select a different space-separated package
list.

`OMB_DATA_DIR` is mounted at `/data/.openmausbot`, so the existing host state
remains the server data directory. The separate `/data` volume holds container
home material such as engine CLI logins. Do not remove or recreate the host
data directory during a rollout.

Godoxy sends both `omb.phillias.cc` and `omb-hooks.phillias.cc` to the Caddy
edge on container port 80. Caddy forwards the app to loopback port 8799 and
the webhook host (or the legacy `/hooks/*` path) to loopback port 8800.
