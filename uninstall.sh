#!/usr/bin/env bash
# Removes the "FrostedGlass" icon theme and restores the settings.
#   ./uninstall.sh            – for the current user
#   ./uninstall.sh --system   – the system-wide installation (sudo)
set -euo pipefail
THEME=FrostedGlass
if [ "${1:-}" = "--system" ]; then
  sudo rm -rf -- "/usr/share/icons/$THEME"
else
  rm -rf -- "${XDG_DATA_HOME:-$HOME/.local/share}/icons/$THEME"
fi

if command -v gsettings >/dev/null 2>&1; then
  if [ "$(gsettings get org.gnome.desktop.interface icon-theme)" = "'$THEME'" ]; then
    gsettings reset org.gnome.desktop.interface icon-theme || true
  fi
  DOCK=org.gnome.shell.extensions.dash-to-dock
  if gsettings list-keys "$DOCK" 2>/dev/null | grep -qx 'show-apps-icon-file'; then
    case "$(gsettings get "$DOCK" show-apps-icon-file)" in
      *FrostedGlass*|*frostedglass-show-apps*) gsettings reset "$DOCK" show-apps-icon-file || true ;;
    esac
  fi
fi

APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
if [ -d "$APPS" ]; then
  for f in "$APPS"/*.desktop; do [ -f "$f" ] && grep -q "^X-FrostedGlass=true" "$f" && rm -f -- "$f"; done; true
fi
for EXT_UUID in frostedglass-dynamic-icons@frostedglass frostedglass-camera-led@frostedglass; do
  command -v gnome-extensions >/dev/null 2>&1 && gnome-extensions disable "$EXT_UUID" >/dev/null 2>&1 || true
  rm -rf -- "${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions/$EXT_UUID"
done
echo "The $THEME theme has been removed."
