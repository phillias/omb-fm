#!/bin/bash
# OMB service wrapper: load vault keys (gateway tokens etc.) for engines, then exec openmausbot
source "$HOME/.agents/keys/load-keys.sh" >/dev/null 2>&1
exec "$HOME/.local/bin/openmausbot" serve --port 8799 --public-url https://omb.phillias.cc --no-pair
