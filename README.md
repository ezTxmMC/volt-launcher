# VoltLauncher

A modern, native Minecraft launcher written completely in [Novus](https://github.com/ezTxmMC/novus) —
combining backend and `.nvh` + [nvh-tailwindcss](https://github.com/ezTxmMC/nvh-tailwindcss) frontend
into a single standalone desktop application with direct start.

Supports multiple Microsoft accounts, skins, all common mod loaders (Vanilla, Fabric, Forge, NeoForge, Quilt),
Synced Packs, game data management (worlds, servers, screenshots, logs, backups), launcher imports, and content
from Modrinth, CurseForge, Technic and FTB.

## Project Structure

| Path | Contents |
| --- | --- |
| `project.nv` | Novus project manifest (`main "src/main.nv"`, `mode "window"`, app `icon`, bundle metadata, `nvh-tailwindcss` dependency). |
| `src/` | Unified Novus source tree: `main.nv` entry point, all backend packages (`core`, `accounts`, `launch`, `mods`, `providers`, `gamedata`, `syncpacks`, `profilemgmt`, `imports`, `logo`, `migration`, `system`, `server`), and the `.nvh` UI (`src/ui/`). |
| `styles/app.css` | Tailwind CSS 4.3 theme & design tokens compiled via `nvh-tailwindcss`. |
| `public/` | Static assets (`assets/`) and compiled Tailwind stylesheet (`app.css`). |
| `tests/` | Pure-Novus test suites (`tests/unit/`, `tests/integration/`, `tests/online/`) powered by `novusc test`. |
| `volt-bridge/` | Standalone native Novus service (`volt-bridge`) that holds the CurseForge developer API key. |

## Quick Start (Direktstart)

Requirement: the Novus compiler `novusc` on your `PATH`.

```bash
# Run directly as a native desktop app
novusc run

# Or build a standalone native executable and start it
novusc build
./volt-launcher

# Package OS installers & portable archives via novusc bundle (deb, rpm, AppImage, exe, msi, msix, pkg, dmg, zip)
novusc bundle -f desktop -o dist

# Run all offline Novus unit & integration tests
novusc test -j 4 tests/unit tests/integration

# Run live online E2E tests (Modrinth / Mojang / Forge / Microsoft endpoints)
novusc test tests/online
```

### CLI Options

```bash
./volt-launcher                  # Native desktop window (WebKitGTK / WebView2 / WKWebView)
./volt-launcher --devtools       # Native window with WebView DevTools enabled
./volt-launcher --serve          # Serve UI in browser on http://localhost:8080 (--port <n>)
./volt-launcher --build-css      # Rebuild public/app.css via nvh-tailwindcss
./volt-launcher --selftest       # Headless UI & backend verification
./volt-launcher --data-dir <dir> # Custom launcher data directory (default ~/.voltlauncher)
./volt-launcher --api-only --port <n> --token <hex> # Headless JSON API mode
```

## CurseForge Bridge

CurseForge requires a developer key that does not belong in a client. Put the key in `volt-bridge/.env` and start
the standalone Novus bridge with `novusc run` (or `novusc build && ./volt-bridge`) inside `volt-bridge/`. Default address: `http://localhost:8787`. Without the bridge,
Modrinth, Technic and FTB remain fully usable.
