#!/usr/bin/env bash
#MISE description="Add an installed GUI app to the launcher (Linux) or ~/Applications (macOS)"
#USAGE arg "<tool>" help="mise tool to add, e.g. github:stablyai/orca or copilot-app"
#USAGE flag "--name <name>" help="name used for the launcher file (default: last part of the tool name)"
#
# Make a GUI app installed by mise show up in the launcher (Linux) or the Dock (macOS).
#
#   Linux:  the install holds an AppImage. Its .desktop file and icon are extracted and
#           written under the XDG data directory, so the app appears in the application
#           menu with its own icon.
#   macOS:  the install holds an .app bundle. It is linked into ~/Applications, from where
#           it can be dragged to the Dock.
#
# The entries point at mise's "latest" link of the tool (installs/<tool>/latest), which
# mise moves to each newer version it installs. A new version therefore needs no new
# entry. Rerunning the task replaces the entry, the icon and the link.
#
# mise reads the #MISE and #USAGE lines above, parses the arguments and flags, and passes
# them as environment variables: usage_tool (required) and usage_name (optional).
# shellcheck disable=SC2154 # usage_* are set by mise from the #USAGE lines, not in this file
set -euo pipefail

latest_dir=$(dirname "$(mise where "$usage_tool")")/latest
if [ ! -d "$latest_dir" ]; then
  echo "no 'latest' install for $usage_tool" >&2
  exit 1
fi
name=${usage_name:-${usage_tool##*/}}

case "$(uname -s)" in
Linux)
  appimage=$(find -H "$latest_dir" -maxdepth 1 -type f -perm -u+x | head -n 1)
  if [ -z "$appimage" ]; then
    echo "no executable found in $latest_dir" >&2
    exit 1
  fi

  data_home=${XDG_DATA_HOME:-$HOME/.local/share}
  apps_dir=$data_home/applications
  icons_dir=$data_home/icons/mise-apps
  slug=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/-$//')
  mkdir -p "$apps_dir" "$icons_dir"

  # Extract the desktop entry and the icons from the AppImage itself.
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  (cd "$work" && "$appimage" --appimage-extract '*.desktop' >/dev/null)
  (cd "$work" && "$appimage" --appimage-extract 'usr/share/*' >/dev/null)
  root=$work/squashfs-root

  desktop=$(find "$root" -name '*.desktop' | head -n 1)
  if [ -z "$desktop" ]; then
    echo "no desktop entry found in $appimage" >&2
    exit 1
  fi
  icon_name=$(sed -n 's/^Icon=//p' "$desktop" | head -n 1)
  # Take the largest size available for that icon name.
  icon=$(find "$root/usr/share/icons" -name "$icon_name.png" -o -name "$icon_name.svg" | sort -V | tail -n 1)
  if [ -z "$icon" ]; then
    echo "no icon named $icon_name found in $appimage" >&2
    exit 1
  fi

  # Replace the previous icon, even if its extension differs.
  rm -f "$icons_dir/$slug".png "$icons_dir/$slug".svg
  icon_out=$icons_dir/$slug.${icon##*.}
  cp -L "$icon" "$icon_out"

  # The AppImage's own Exec (AppRun, or the binary name) only works inside the image.
  # Write the entry to a temporary file first, then move it into place.
  entry=$apps_dir/mise-$slug.desktop
  tmp_entry=$work/entry.desktop
  sed -e "s|^Exec=.*|Exec=\"$appimage\" %U|" \
    -e "s|^Icon=.*|Icon=$icon_out|" \
    -e '/^TryExec=/d' "$desktop" >"$tmp_entry"
  mv -f "$tmp_entry" "$entry"

  if command -v update-desktop-database >/dev/null; then
    update-desktop-database "$apps_dir" || true
  fi
  echo "added $entry (icon: $icon_out)"
  ;;
Darwin)
  app=$(find -H "$latest_dir" -maxdepth 3 -name '*.app' -prune -print | head -n 1)
  if [ -z "$app" ]; then
    echo "no .app bundle found in $latest_dir" >&2
    exit 1
  fi

  apps_dir=$HOME/Applications
  mkdir -p "$apps_dir"
  ln -sfn "$app" "$apps_dir/$(basename "$app")"
  echo "linked $apps_dir/$(basename "$app")"
  echo "drag it from ~/Applications to the Dock to pin it"
  ;;
*)
  echo "unsupported OS: $(uname -s)" >&2
  exit 1
  ;;
esac
