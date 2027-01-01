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
`ghcr.io/phillias/omb-fm:latest`, published by the repository's
GitHub Actions workflow for pushes to `main` and version tags. Local builds use
the repository `Dockerfile` for the host architecture. Engine CLIs are not
baked into the default image: host agents connect over ACP through the read-only runtime mounts in `compose.yaml`.

The default mount sources are disabled with `/dev/null`, so hosts without mise or OpenCode still validate and start the deployment.
Set `OMB_MISE_INSTALLS_DIR`, `OMB_MISE_SHIMS_DIR`, `OMB_OPENCODE_DATA_DIR`, `OMB_OPENCODE_CONFIG_DIR`, and `OMB_LOCAL_BIN_DIR` to the corresponding host directories when they exist.
Each mount destination can also be changed with its matching `*_MOUNT` variable.
`OMB_AGENT_MOUNT_ROOT` defaults to the host's `$HOME` so mise shims that point at the host's absolute `.local/bin/mise` path remain runnable in the container.

The shim and local-bin mount destinations are supplied to the server through `OMB_EXTRA_PATH`, ahead of the container PATH.
Set `OMB_EXTRA_PATH` yourself only when replacing that default, and include the mounted shim and bin destinations in the replacement value.

To opt into the image's npm engine fallback, set `ENGINES` to a space-separated list of packages and start with `OMB_BUILD=1`.
At runtime, Settings → Engines can also install npm engines into `/data/tools/npm`, which remains the app-managed path ahead of other engines.

`OMB_DATA_DIR` is mounted at `/data/.openmausbot`, so the existing host state
remains the server data directory. The separate `/data` volume holds container
home material such as engine CLI logins. Do not remove or recreate the host
data directory during a rollout.

Godoxy sends `omb.phillias.cc` to the host-networked server. Add the hostapps
rules in [`GODOXY.md`](GODOXY.md) so `/hooks/<id>` is forwarded unchanged to
the webhook receiver on `127.0.0.1:8800` and all other requests go to
`127.0.0.1:8799`. The separate `omb-hooks.phillias.cc` hostname is no longer
required.
