# Godoxy wiring for the OMB tenant

The OMB service uses host networking and binds only to `127.0.0.1:8799`
(server) and `127.0.0.1:8800` (webhook receiver). Godoxy terminates TLS and
routes the public `omb.phillias.cc` host directly to those loopback ports.

Add this block to the `omb` hostapp in the selfhost checkout's
`godoxy/config/hostapps.oci1.yml.part`:

```yaml
omb:
  host: 127.0.0.1
  port: :8799
  homepage:
    name: OpenMausBot
    category: agents
  rules: |-
    path glob("/hooks/*") {
      proxy http://127.0.0.1:8800
    }
    default {
      proxy http://127.0.0.1:8799
    }
```

The path rule keeps the endpoint URL as `https://omb.phillias.cc/hooks/<id>`
and forwards that path unchanged to the receiver. The fallback
keeps the UI, pairing page, API, and SSE stream on the server port. No
`omb-hooks.phillias.cc` host or Caddy service is needed.

For an image that outsources browsers to the host, build with
`BROWSERS=none` and provide the runtime browser dependencies explicitly. The
container then needs `agent-browser` on `PATH` and a Chromium/Chrome binary;
set `AGENT_BROWSER_EXECUTABLE_PATH` to the bind-mounted binary and provide its
compatible shared libraries, or run the browser-capable HOST agent on the host
and connect to it over ACP. The default `BROWSERS=chromium` image keeps
the current bundled browser behavior; do not switch the live deployment to
the host-browser variant without testing its sandbox, shared-memory, and
profile paths.

After editing the selfhost file, render/reload Godoxy using the selfhost
runbook. Verify the isolated OMB deployment before touching live data, then
check the live edge with this checklist:

- `https://omb.phillias.cc` returns HTTP 200.
- `https://omb.phillias.cc/pair` is reachable.
- An existing `/hooks/<id>` receiver URL reaches the webhook listener on
  port 8800 and still accepts its hook secret.
- The UI's SSE request stays streaming without proxy buffering.
- `docker compose -f deploy/omb/compose.yaml ps` shows one OMB container and
  no `omb-caddy-1` container.
- The host root filesystem remains below 97% used.
