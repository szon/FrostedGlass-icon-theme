#!/usr/bin/env bash
# Change the "Show Applications" button in the installed FrostedGlass theme.
#
# Usage:
#   ./change-button.sh                 – shows the list and asks for a choice
#   ./change-button.sh NAME            – search-grid, rocket, dots or squircle
#   ./change-button.sh FILE.svg        – your own symbol (any SVG file)
#   ./change-button.sh --list          – list the available buttons
#   ./change-button.sh --diagnose      – show what is set (when the button does not change)
# Options:
#   --theme DIR        folder of the installed theme (found automatically by default)
#   -h, --help         this help
set -euo pipefail

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; }

T=""; ARG=""; LIST=0; DIAG=0
while [ $# -gt 0 ]; do
  case "$1" in
    --theme) T="${2:?missing folder}"; shift 2 ;;
    --theme=*) T="${1#*=}"; shift ;;
    --list|-l) LIST=1; shift ;;
    --diagnose|--diag) DIAG=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) ARG="$1"; shift ;;
  esac
done

if [ -z "$T" ]; then
  for d in "${XDG_DATA_HOME:-$HOME/.local/share}/icons/FrostedGlass" /usr/share/icons/FrostedGlass; do
    if [ -f "$d/buttons/buttons.list" ]; then T="$d"; break; fi
  done
fi
if [ -z "$T" ] || [ ! -f "$T/buttons/buttons.list" ]; then
  echo "The FrostedGlass theme is not installed (run ./install.sh first)." >&2; exit 1
fi

mapfile -t L < <(grep -v '^#' "$T/buttons/buttons.list" | grep -v '^[[:space:]]*$')
CUR="$(sed -n 's/^button=//p' "$T/variant.conf" 2>/dev/null || true)"; CUR="${CUR:-search-grid}"
show() {
  local i=1 l
  for l in "${L[@]}"; do printf '  %2d) %-10s %s\n' "$i" "${l%%|*}" "${l#*|}"; i=$((i + 1)); done
  printf '  %2d) %-10s %s\n' "$i" "file" "your own SVG file"
}

if [ "$LIST" = 1 ]; then echo "Current button: $CUR"; show; exit 0; fi

if [ "$DIAG" = 1 ]; then
  echo "FrostedGlass theme:        $T"
  echo "Selected button:         $CUR"
  if command -v gsettings >/dev/null 2>&1; then
    echo "Active icon theme:       $(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)"
    if gsettings list-keys org.gnome.shell.extensions.dash-to-dock 2>/dev/null | grep -qx show-apps-icon-file; then
      echo "Dock – custom icon:      $(gsettings get org.gnome.shell.extensions.dash-to-dock show-apps-icon-file)"
    else
      echo "Dock – custom icon:      (this dock has no such option – it uses the icon from the theme)"
    fi
  fi
  for n in view-app-grid-symbolic view-app-grid-ubuntu-symbolic; do
    f="$T/symbolic/actions/$n.svg"
    if [ -e "$f" ]; then echo "File $n: $(readlink -f "$f") ($(md5sum < "$f" | cut -c1-8))"; else echo "File $n: MISSING"; fi
  done
  for d in "${XDG_DATA_HOME:-$HOME/.local/share}/icons" /usr/share/icons; do
    for t in "$d"/*/; do
      t="${t%/}"; [ "$t" = "$T" ] && continue
      for n in view-app-grid-symbolic view-app-grid-ubuntu-symbolic; do
        found=$(find "$t" \( -name "$n.svg" -o -name "$n.png" \) 2>/dev/null | head -1 || true)
        [ -n "$found" ] && echo "Another theme with this icon: $found"
      done
    done
  done | sort -u | head -8 || true
  if [ -f "$T/icon-theme.cache" ]; then echo "Icon cache:              $(date -r "$T/icon-theme.cache" '+%F %T')"; fi
  exit 0
fi

if [ -z "$ARG" ]; then
  if [ ! -t 0 ]; then echo "Give a button name or an SVG file (see --list)." >&2; exit 1; fi
  echo "Current button: $CUR"; echo; show; echo
  read -r -p "Number or name of the button [1]: " ARG
  ARG="${ARG:-1}"
  if [[ "$ARG" =~ ^[0-9]+$ ]]; then
    if [ "$ARG" -ge 1 ] && [ "$ARG" -le "${#L[@]}" ]; then ARG="${L[$((ARG - 1))]%%|*}"
    elif [ "$ARG" -eq $(( ${#L[@]} + 1 )) ]; then ARG="file"
    else echo "Invalid number." >&2; exit 1; fi
  fi
  if [ "$ARG" = "file" ]; then read -r -e -p "Path to the SVG file: " ARG; ARG="${ARG/#\~/$HOME}"; fi
fi

# permissions (a system-wide theme needs sudo)
SUDO=""; [ -w "$T/symbolic/actions" ] || SUDO=sudo
TARGET="$T/symbolic/actions/view-app-grid-symbolic.svg"
DOCK=org.gnome.shell.extensions.dash-to-dock
HAVE_DOCK=0
if command -v gsettings >/dev/null 2>&1 && gsettings list-keys "$DOCK" 2>/dev/null | grep -qx 'show-apps-icon-file'; then HAVE_DOCK=1; fi
dock_set()   { [ "$HAVE_DOCK" = 1 ] && gsettings set "$DOCK" show-apps-icon-file "$1" 2>/dev/null || true; }
dock_reset() {
  [ "$HAVE_DOCK" = 1 ] || return 0
  case "$(gsettings get "$DOCK" show-apps-icon-file 2>/dev/null)" in *FrostedGlass*|*frostedglass*|*MilkyGlass*|*milkyglass*|*Tafla*|*tafla*) gsettings reset "$DOCK" show-apps-icon-file || true ;; esac
}

is_name=0; for l in "${L[@]}"; do [ "${l%%|*}" = "$ARG" ] && is_name=1; done
if [ "$is_name" = 1 ]; then
  case "$ARG" in
    rocket)
      $SUDO cp -f "$T/buttons/rocket.svg" "$TARGET"
      dock_set "$T/scalable/apps/frostedglass-show-apps-rocket.svg" ;;
    *)
      $SUDO cp -f "$T/buttons/$ARG.svg" "$TARGET"
      dock_reset ;;
  esac
  NAME="$ARG"
elif [ -f "$ARG" ]; then
  case "$ARG" in *.svg|*.SVG) ;; *) echo "The file must be an SVG: $ARG" >&2; exit 1 ;; esac
  grep -qi '<svg' "$ARG" || { echo "This does not look like an SVG file: $ARG" >&2; exit 1; }
  $SUDO cp -f "$ARG" "$T/buttons/custom.svg"
  $SUDO cp -f "$ARG" "$TARGET"
  # in the dock (if it supports a custom icon) the original colors are kept; elsewhere GNOME recolors the symbol
  dock_set "$T/buttons/custom.svg"
  NAME="file:$(basename "$ARG")"
else
  echo "Unknown button or file: $ARG (see --list)" >&2; exit 1
fi

if [ -f "$T/variant.conf" ] && grep -q '^button=' "$T/variant.conf"; then
  $SUDO sed -i "s|^button=.*|button=$NAME|" "$T/variant.conf"
else
  echo "button=$NAME" | $SUDO tee -a "$T/variant.conf" >/dev/null
fi
$SUDO touch "$T" "$T/symbolic/actions"
for c in gtk-update-icon-cache gtk4-update-icon-cache; do
  if command -v "$c" >/dev/null 2>&1; then $SUDO "$c" -q -f -t "$T" 2>/dev/null || true; fi
done
# GNOME Shell keeps loaded icons in memory – a quick theme switch forces a reload
if command -v gsettings >/dev/null 2>&1; then
  cur_theme="$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null || true)"
  if [ "$cur_theme" = "'FrostedGlass'" ]; then
    gsettings set org.gnome.desktop.interface icon-theme Adwaita 2>/dev/null || true
    sleep 1
    gsettings set org.gnome.desktop.interface icon-theme FrostedGlass 2>/dev/null || true
  fi
fi
echo "→ \"Show Applications\" button: $NAME"
echo "  If the dock still shows the old button, log out and log back in."
echo "  If that does not help, run: $0 --diagnose"
