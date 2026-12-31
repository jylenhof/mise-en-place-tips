# Installing GUI apps with mise (AppImage on Linux, DMG on macOS) and adding them to the launcher or Dock

Some desktop apps are not CLI tools: they ship as a single AppImage on Linux and as a `.dmg` on macOS, and are published on GitHub like any other release. `mise` can install them with the `github` backend, and the same `[tools]` entry can cover both platforms.

This tip uses two examples:

- [Orca](https://github.com/stablyai/orca) (`github:stablyai/orca`)
- The GitHub Copilot app (`github:github/app`)

## Install for each platform

Use `platforms` to pick one asset per OS and architecture. `linux-x64` and `macos-arm64` / `macos-x64` are the platform keys `mise` uses.

```toml
[tool_alias]
# the repository is named "app", so give the tool a clearer name
copilot-app = "github:github/app"

[tools."github:stablyai/orca"]
version = "latest"
platforms.linux-x64 = { asset_pattern = "orca-linux.AppImage", bin = "orca-ide" }
platforms.macos-arm64 = { asset_pattern = "orca-macos-arm64.dmg" }
platforms.macos-x64 = { asset_pattern = "orca-macos-x64.dmg" }

[tools.copilot-app]
version = "latest"
platforms.linux-x64 = { asset_pattern = "GitHub-Copilot-linux-x64.AppImage", bin = "github-copilot" }
platforms.macos-arm64 = { asset_pattern = "GitHub-Copilot-darwin-arm64.dmg" }
platforms.macos-x64 = { asset_pattern = "GitHub-Copilot-darwin-x64.dmg" }
```

Notes:

- On Linux, `bin` sets the name of the executable that `mise` puts on your `PATH`. Here it renames the AppImage to `orca-ide` and `github-copilot`.
- `asset_pattern` is required: the release assets have no version in their names, and the `github` backend would otherwise pick a different asset.
- A `.dmg` is never chosen automatically, so `asset_pattern` must name it.
- `copilot-app` is a [`tool_alias`](../tips_001/README.md): the repository is `app`, which is too generic as a tool name.

## Add a launcher entry and icon

An AppImage carries its own `.desktop` file and icon, but the desktop does not know about it until the file is copied to the XDG directories. The script `mise-tasks/desktop-entry.sh` does that for you:

- **Linux:** it extracts the `.desktop` file and icon from the AppImage and writes them to `~/.local/share/applications/` and `~/.local/share/icons/mise-apps/`. `Exec=` points at the app's `latest` install, so the app appears in your application menu with its icon.
- **macOS:** it links the `.app` bundle from the `latest` install into `~/Applications`. Then drag it to the Dock.

The `latest` link is the one mise keeps in each tool's install directory (`installs/<tool>/latest`). mise moves it when it installs a newer version, and leaves it alone when an older one is installed. The entries therefore keep working across updates without any change.

The task is the script itself: `mise-tasks/desktop-entry.sh`. `mise` discovers files in `mise-tasks/` automatically, and reads its `#MISE` and `#USAGE` header lines for the description, arguments and flags. `mise` validates the arguments and generates `--help`, and the script reads them from the `usage_*` environment variables:

```bash
#!/usr/bin/env bash
#MISE description="Add an installed GUI app to the launcher (Linux) or ~/Applications (macOS)"
#USAGE arg "<tool>" help="mise tool to add, e.g. github:stablyai/orca or copilot-app"
#USAGE flag "--name <name>" help="name used for the launcher file (default: last part of the tool name)"
```

Then run:

```bash
mise install
mise run desktop-entry github:stablyai/orca --name Orca
mise run desktop-entry copilot-app
```

After an update, rerun the task to refresh the icon and the version in the entry. Rerunning replaces the existing entry, icon and link, so it is safe to run as often as you like.

## Icons on macOS

The Dock takes its icon from the `.app` bundle, so there is nothing to extract: once the app is linked in `~/Applications`, drag it to the Dock and it keeps its own icon.

## Limits

- The Linux script was tested with Orca 1.4.327 and GitHub Copilot 1.8.0 (AppImages), on Linux x86_64 with mise 2026.12.21. The update path was tested by installing Orca 1.4.329 over 1.4.327 and rerunning the task.
- The macOS part has not been run on a Mac. The DMG layout was checked by listing the archive contents, so the script searches for the `.app` rather than assuming a path.
