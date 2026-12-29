# OpenMausBot host tooling source

This directory is a standalone chezmoi source state for host tooling. The
authoritative server deployment is `deploy/omb/compose.yaml`; the systemd unit
here is not the server runtime.

The prod-role host must provide `BWS_ACCESS_TOKEN` and
`OMB_BWS_LOAD_KEYS_SECRET_ID`. The referenced BWS secret is the shell fragment
normally installed as `~/.agents/keys/load-keys.sh`; it is rendered privately
by chezmoi and loaded only when the service starts.

Apply this source with its matching config:

```sh
chezmoi apply \
  --source "$PWD/deploy/chezmoi" \
  --config "$PWD/deploy/chezmoi/.chezmoi.toml"
systemctl --user daemon-reload
```

From the repository checkout, start the server with:

```sh
deploy/omb/up.sh
```

The command must run from a fresh checkout of this repository. Do not commit a
rendered file or a BWS access token. The source templates contain identifiers
and template calls only; secret values come from BWS at apply time.
