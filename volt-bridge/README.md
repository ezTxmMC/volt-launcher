# VoltLauncher CurseForge Bridge

CurseForge's API requires a per-developer key. Distributing that key inside the launcher would
hand it to every user, so this standalone native [Novus](https://github.com/ezTxmMC/novus) service
holds the key instead and proxies requests with zero external dependencies.

## Quick Start

Requirement: `novusc` on your `PATH` (and `curl` for upstream HTTPS requests).

```bash
cd volt-bridge
cp .env.example .env      # paste your key into CURSEFORGE_API_KEY
novusc run                # run directly
```

Or compile a standalone native binary:

```bash
cd volt-bridge
novusc build
./volt-bridge
```

Get a developer key at <https://console.curseforge.com> (Settings -> API Keys).

The bridge reads `.env` automatically from the current working directory (or next to the binary,
or via `--env-file <path>`). Environment variables already set in your shell take precedence.

On startup the bridge prints whether the key was loaded and whether CurseForge accepted it:

```
[bridge] CurseForge bridge listening on http://127.0.0.1:8787
[bridge] API key loaded: aBcD…wXyZ (60 chars)
[bridge] CurseForge accepted the key - discovery is ready.
```

## CLI Options & Configuration

```bash
./volt-bridge --env-file /etc/volt-bridge.env
./volt-bridge --host 0.0.0.0 --port 8787
./volt-bridge --no-startup-check
./volt-bridge --version
```

| Variable             | Default                                                  | Purpose                                                                 |
| -------------------- | -------------------------------------------------------- | ----------------------------------------------------------------------- |
| `CURSEFORGE_API_KEY` | _(empty)_                                                | CurseForge developer API key (quotes/whitespace stripped automatically) |
| `HOST`               | `127.0.0.1`                                              | Bind interface                                                          |
| `PORT`               | `8787`                                                   | Listen port                                                             |
| `CURSEFORGE_API_URL` | `https://api.curseforge.com`                             | Upstream API base URL                                                   |
| `CACHE_TTL_SECONDS`  | `300`                                                    | In-memory TTL cache lifetime (max 500 entries)                          |
| `REQUEST_TIMEOUT_MS` | `20000`                                                  | Upstream request timeout in milliseconds                                |
| `ALLOWED_ORIGINS`    | `*`                                                      | CORS origin (`*` or comma-separated allowlist)                          |
| `BRIDGE_USER_AGENT`  | `VoltLauncher-Bridge/0.3.0 (+https://volt-launcher.app)` | Outbound `User-Agent` header                                            |
| `WORKERS`            | `16`                                                     | Concurrent worker threads handling connections (1..128)                 |

## Endpoints

The bridge mirrors CurseForge's own routes so it stays thin and stable — VoltLauncher does all
normalisation. It adds authentication, a thread-safe TTL cache, gzip compression, CORS and two
conveniences (`/health` and inlined `descriptionHtml`):

| Route                               | Purpose                                                                    |
| ----------------------------------- | -------------------------------------------------------------------------- |
| `GET /health`                       | Reports whether the bridge is up and whether its key works                 |
| `GET /v1/mods/search`               | Project discovery                                                          |
| `GET /v1/mods/:modId`               | Project detail, with the rendered description inlined as `descriptionHtml` |
| `GET /v1/mods/:modId/files`         | Versions of a project                                                      |
| `GET /v1/mods/:modId/files/:fileId` | Single version of a project                                                |
| `GET /v1/files/:fileId`             | Single file lookup                                                         |
| `POST /v1/mods/files`               | Bulk file lookup, used when installing a modpack manifest                  |
| `POST /v1/fingerprints`             | Murmur2 fingerprint identification                                         |
| `POST /v1/mods`                     | Bulk project lookup                                                        |
| `GET /v1/categories`                | Category listing                                                           |

## Tests

```bash
cd volt-bridge
novusc build --offline
novusc test -v
```

## Running as a Service

```bash
# systemd --user example
systemd-run --user --unit=volt-bridge --working-directory="$PWD" ./volt-bridge
```
