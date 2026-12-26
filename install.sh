#!/usr/bin/env bash
# Installer for the "FrostedGlass" icon theme (frosted milky-glass style) for GNOME / Ubuntu
#
# Apps that have no icon in this theme automatically get their own logo (taken from your system)
# on a FrostedGlass tile, so every icon in the app grid has the same shape.
#
# Usage:
#   ./install.sh                         – asks about the folder color and the app-grid button
#   ./install.sh --folders=green --button=rocket
#   ./install.sh -y                      – no questions, use defaults
#
# Options:
#   --folders=COLOR     blue | teal | green | yellow | orange | red | pink | purple | graphite | dark
#                       or the same with a -yaru suffix (gray front, colored back), e.g. green-yaru
#   --button=NAME       "Show Applications" button: search-grid (default) | rocket | dots | squircle
#   --button=FILE.svg   your own button symbol (any SVG file)
#                       (you can change it later with ./change-button.sh)
#   --icons=MODE        static (default) | dynamic – dynamic icons change while the app is running
#                       (Files, Camera, Rhythmbox, Mixxx, video player, Transmission, OBS, Terminal);
#                       uses a small GNOME Shell extension, active after you log out and log back in;
#                       may not work in non-standard panels and docks (e.g. Dash to Panel, Plank)
#   --skip=name1,...    these apps keep their original icon, without a tile
#   --system            install for all users (sudo)
#   --no-snaps          do not replace icons of snap apps (Firefox, App Center etc.)
#   --list              show the available variants and exit
#   -y, --yes           do not ask, use defaults (or the given options)
#   -h, --help          this help
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
THEME=FrostedGlass
VAR="$HERE/variants"

_BASE=(blue teal green yellow orange red pink purple graphite dark)
_LBL=(Blue Teal Green Yellow Orange Red Pink Purple Graphite Dark)
FOLDER_VARIANTS=("${_BASE[@]}")
FOLDER_LABELS=("${_LBL[@]}")
for i in "${!_BASE[@]}"; do
  FOLDER_VARIANTS+=("${_BASE[$i]}-yaru")
  FOLDER_LABELS+=("${_LBL[$i]} Yaru – gray front, colored back")
done
FOLDERS_CHOICE=""
BUTTON_CHOICE=""
SKIP=""
ICONS_CHOICE=""
SYSTEM=0
SNAPS=1
ASK=1

usage() { sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; }

for arg in "$@"; do
  case "$arg" in
    --folders=*)   FOLDERS_CHOICE="${arg#*=}" ;;
    --button=*)    BUTTON_CHOICE="${arg#*=}"; BUTTON_CHOICE="${BUTTON_CHOICE/#\~/$HOME}" ;;
    --skip=*)      SKIP="${arg#*=}" ;;
    --icons=*)     ICONS_CHOICE="${arg#*=}" ;;
    --system)      SYSTEM=1 ;;
    --no-snaps)    SNAPS=0 ;;
    -y|--yes)      ASK=0 ;;
    --list)
      echo "Folders: ${FOLDER_VARIANTS[*]}"
      echo "Buttons: $(grep -v '^#' "$VAR/buttons/buttons.list" | cut -d'|' -f1 | tr '\n' ' ')+ your own SVG file"
      exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $arg (see --help)" >&2; exit 1 ;;
  esac
done

# without a terminal we cannot ask
[ -t 0 ] || ASK=0

in_list() { local x="$1"; shift; for v in "$@"; do [ "$v" = "$x" ] && return 0; done; return 1; }

choose() {  # choose "Question" default_index names[@] labels[@]  → echo name
  local question="$1" def="$2"; shift 2
  local -n names=$1 labels=$2
  local i ans
  {
    echo
    echo "$question"
    for i in "${!names[@]}"; do
      printf '  %2d) %s%s\n' $((i + 1)) "${labels[$i]}" "$([ "$i" = "$def" ] && echo '  [default]')"
    done
  } >&2
  while true; do
    read -r -p "Choose a number [$((def + 1))]: " ans
    ans="${ans:-$((def + 1))}"
    if [[ "$ans" =~ ^[0-9]+$ ]] && [ "$ans" -ge 1 ] && [ "$ans" -le "${#names[@]}" ]; then
      echo "${names[$((ans - 1))]}"; return
    fi
    if in_list "$ans" "${names[@]}"; then echo "$ans"; return; fi
    echo "  Invalid choice, please try again." >&2
  done
}

if [ ! -f "$HERE/$THEME/index.theme" ] || [ ! -d "$VAR" ]; then
  echo "Could not find the $THEME/ and variants/ folders next to this script." >&2; exit 1
fi

mapfile -t _BL < <(grep -v '^#' "$VAR/buttons/buttons.list" | grep -v '^[[:space:]]*$')
BUTTON_VARIANTS=(); BUTTON_LABELS=()
for l in "${_BL[@]}"; do BUTTON_VARIANTS+=("${l%%|*}"); BUTTON_LABELS+=("${l#*|}"); done
BUTTON_VARIANTS+=(file); BUTTON_LABELS+=("Your own SVG file")

if [ -n "$BUTTON_CHOICE" ] && ! in_list "$BUTTON_CHOICE" "${BUTTON_VARIANTS[@]}" && [ ! -f "$BUTTON_CHOICE" ]; then
  echo "Unknown button or file: $BUTTON_CHOICE (available: ${BUTTON_VARIANTS[*]%file} or a path to an SVG file)" >&2; exit 1
fi
if [ -n "$FOLDERS_CHOICE" ] && ! in_list "$FOLDERS_CHOICE" "${FOLDER_VARIANTS[@]}"; then
  echo "Unknown folder color: $FOLDERS_CHOICE (available: ${FOLDER_VARIANTS[*]})" >&2; exit 1
fi

echo "FrostedGlass – frosted milky-glass icon theme"
if [ -z "$FOLDERS_CHOICE" ]; then
  if [ "$ASK" = 1 ]; then FOLDERS_CHOICE=$(choose "Folder color:" 0 FOLDER_VARIANTS FOLDER_LABELS)
  else FOLDERS_CHOICE=blue; fi
fi
if [ -z "$BUTTON_CHOICE" ]; then
  if [ "$ASK" = 1 ]; then BUTTON_CHOICE=$(choose "\"Show Applications\" button:" 0 BUTTON_VARIANTS BUTTON_LABELS)
  else BUTTON_CHOICE=search-grid; fi
fi
ICON_MODES=(static dynamic)
ICON_LABELS=("Static icons – always the same" "Dynamic icons – some icons change while the app is running: Files, Camera, Rhythmbox, Mixxx, video player, Transmission, OBS, Terminal (requires logging out and back in once)")
if [ -n "$ICONS_CHOICE" ] && ! in_list "$ICONS_CHOICE" "${ICON_MODES[@]}"; then
  echo "Unknown icon mode: $ICONS_CHOICE (available: static, dynamic)" >&2; exit 1
fi
if [ -z "$ICONS_CHOICE" ]; then
  if [ "$ASK" = 1 ]; then ICONS_CHOICE=$(choose "Icon behavior:" 0 ICON_MODES ICON_LABELS)
  else ICONS_CHOICE=static; fi
fi
if [ "$BUTTON_CHOICE" = "file" ]; then
  read -r -e -p "Path to the SVG file: " BUTTON_CHOICE
  BUTTON_CHOICE="${BUTTON_CHOICE/#\~/$HOME}"
  [ -f "$BUTTON_CHOICE" ] || { echo "No such file: $BUTTON_CHOICE" >&2; exit 1; }
fi

if [ "$SYSTEM" = 1 ]; then
  DEST=/usr/share/icons; SUDO=sudo
else
  DEST="${XDG_DATA_HOME:-$HOME/.local/share}/icons"; SUDO=
fi
T="$DEST/$THEME"

echo
echo "→ Folders: $FOLDERS_CHOICE, button: $BUTTON_CHOICE${SKIP:+, original icons: $SKIP}"
echo "→ Installing to $T"
$SUDO mkdir -p "$DEST"
$SUDO rm -rf -- "${DEST:?}/$THEME"
$SUDO cp -a "$HERE/$THEME" "$DEST/"
$SUDO cp -a --remove-destination "$VAR/folders/$FOLDERS_CHOICE/." "$T/scalable/places/"
# Files (Nautilus) app icon in the same color as the folders
[ -d "$VAR/files/$FOLDERS_CHOICE/apps" ] && $SUDO cp -a --remove-destination "$VAR/files/$FOLDERS_CHOICE/apps/." "$T/scalable/apps/"
# dynamic icons: closed folder while Files is not running, open folder (*-running) while it is
if [ "$ICONS_CHOICE" = dynamic ] && [ -d "$VAR/files-dynamic/$FOLDERS_CHOICE/apps" ]; then
  $SUDO cp -a --remove-destination "$VAR/files-dynamic/$FOLDERS_CHOICE/apps/." "$T/scalable/apps/"
fi
if [ "$ICONS_CHOICE" = dynamic ] && [ -d "$VAR/dynamic/apps" ]; then
  $SUDO cp -a --remove-destination "$VAR/dynamic/apps/." "$T/scalable/apps/"
fi
$SUDO cp -a "$VAR/buttons" "$T/buttons"
$SUDO cp -f "$HERE/change-button.sh" "$T/buttons/change-button.sh"
printf 'folders=%s\nskip=%s\nicons=%s\n' "$FOLDERS_CHOICE" "$SKIP" "$ICONS_CHOICE" | $SUDO tee "$T/variant.conf" >/dev/null
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  $SUDO gtk-update-icon-cache -q -f -t "$T" || true
fi

if command -v gsettings >/dev/null 2>&1; then
  echo "→ Enabling the $THEME icon theme"
  gsettings set org.gnome.desktop.interface icon-theme "$THEME" 2>/dev/null || true
  # GNOME sometimes does not refresh icons when the same name is set again – switch for a moment
  gsettings set org.gnome.desktop.interface icon-theme Adwaita 2>/dev/null || true
  gsettings set org.gnome.desktop.interface icon-theme "$THEME" 2>/dev/null || true
fi

# Dynamic icons extension (icons that change while an app is running)
EXT_UUID=frostedglass-dynamic-icons@frostedglass
EXT_BASE="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"
set_ext() {  # set_ext on|off UUID – adds/removes UUID in the list of enabled extensions
  command -v gsettings >/dev/null 2>&1 && gsettings list-keys org.gnome.shell >/dev/null 2>&1 || return 0
  local cur new; cur=$(gsettings get org.gnome.shell enabled-extensions 2>/dev/null || echo "@as []")
  new=$(python3 - "$1" "$2" "$cur" <<'PY'
import ast, sys
mode, uuid, cur = sys.argv[1:4]
cur = cur.replace("@as ", "")
lst = [x for x in ast.literal_eval(cur) if x != uuid]
if mode == "on": lst.append(uuid)
print("[" + ", ".join("'%s'" % x for x in lst) + "]")
PY
) && gsettings set org.gnome.shell enabled-extensions "$new" 2>/dev/null || true
}
# the older camera-only extension is replaced by the dynamic icons extension
rm -rf -- "$EXT_BASE/frostedglass-camera-led@frostedglass"; set_ext off frostedglass-camera-led@frostedglass
if [ "$ICONS_CHOICE" = dynamic ] && [ -d "$HERE/extension/$EXT_UUID" ]; then
  echo "→ Installing the dynamic icons GNOME Shell extension"
  mkdir -p "$EXT_BASE/$EXT_UUID" && cp -a "$HERE/extension/$EXT_UUID/." "$EXT_BASE/$EXT_UUID/"
  command -v gsettings >/dev/null 2>&1 && gsettings set org.gnome.shell disable-user-extensions false 2>/dev/null || true
  set_ext on "$EXT_UUID"
  RELOGIN_NOTE=1
else
  rm -rf -- "$EXT_BASE/$EXT_UUID"; set_ext off "$EXT_UUID"
fi

# "Show Applications" button
bash "$HERE/change-button.sh" --theme "$T" "$BUTTON_CHOICE" | sed -n '1p'

# Copies of .desktop files with a replaced icon name (marked X-FrostedGlass=true)
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
declare -A DONE=()
override() {  # override source_file icon_name
  local src="$1" icon="$2" dst cur
  [ -n "${DONE[$src]:-}" ] && return 0
  DONE[$src]=1
  dst="$APPS/$(basename "$src")"
  if [ -f "$dst" ] && ! grep -q '^X-FrostedGlass=true' "$dst"; then return 0; fi
  cur="$(grep -m1 '^Icon=' "$src" | cut -d= -f2- || true)"
  case "$src" in
    /var/lib/snapd/*) ;;                          # snaps – always
    *) [[ "$cur" == /* ]] || return 0 ;;          # others – only when the icon is a path
  esac
  sed -e "s|^Icon=.*|Icon=$icon|" "$src" > "$dst"
  grep -q '^X-FrostedGlass=true' "$dst" || sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nX-FrostedGlass=true/' "$dst"
  echo "→ App icon: $(basename "$src") → $icon"
}

# Snaps (and some other apps) put a path to the icon in their .desktop files instead of a name,
# so an icon theme cannot reach them. We make local copies that use the icon name from the theme.
mkdir -p "$APPS"
# copies made by older versions of this theme (Tafla, MilkyGlass) or with "frostedglass-logo-…" icons are made again (or removed)
for f in "$APPS"/*.desktop; do
  [ -f "$f" ] || continue
  if grep -q '^X-Tafla=true\|^X-MilkyGlass=true' "$f"; then rm -f "$f"; continue; fi
  grep -q '^X-FrostedGlass=true' "$f" && grep -q '^Icon=frostedglass-logo-' "$f" && rm -f "$f"
done
if [ "$SNAPS" = 1 ]; then
  while read -r id icon; do
    for dir in /var/lib/snapd/desktop/applications /usr/share/applications; do
      if [ -f "$dir/$id" ]; then override "$dir/$id" "$icon"; fi
    done
  done <<'MAP'
firefox_firefox.desktop firefox
firefox.desktop firefox
firefox-esr.desktop firefox
thunderbird_thunderbird.desktop thunderbird
thunderbird.desktop thunderbird
signal-desktop_signal-desktop.desktop signal-desktop
signal-desktop.desktop signal-desktop
teams-for-linux_teams-for-linux.desktop teams-for-linux
teams-for-linux.desktop teams-for-linux
snap-store_snap-store.desktop snap-store
snap-store_ubuntu-software.desktop snap-store
update-manager.desktop update-manager
software-properties-gtk.desktop software-properties
software-properties-livepatch.desktop software-properties
software-properties-drivers.desktop jockey
firmware-updater_firmware-updater.desktop firmware-updater
desktop-security-center_desktop-security-center.desktop desktop-security-center
usb-creator-gtk.desktop usb-creator-gtk
gnome-language-selector.desktop gnome-language-selector
nm-connection-editor.desktop nm-connection-editor
gnome-session-properties.desktop session-properties
system-config-printer.desktop system-config-printer
org.gnome.DejaDup.desktop org.gnome.DejaDup
deja-dup.desktop org.gnome.DejaDup
resources_resources.desktop net.nokyan.Resources
org.gnome.Sysprof.desktop org.gnome.Sysprof
net.nokyan.Resources.desktop net.nokyan.Resources
org.gnome.Shotwell.desktop org.gnome.Shotwell
org.gnome.Shotwell.Viewer.desktop org.gnome.Shotwell
shotwell-viewer.desktop org.gnome.Shotwell
org.gnome.PowerStats.desktop org.gnome.PowerStats
org.gnome.Screenshot.desktop org.gnome.Screenshot
gnome-gtk-theme-setting.desktop gtk-theme-config
MAP
  # other snaps for which the theme has an icon named after the snap
  if [ -d /var/lib/snapd/desktop/applications ]; then
    for src in /var/lib/snapd/desktop/applications/*.desktop; do
      [ -f "$src" ] || continue
      name="$(basename "$src" .desktop)"; snap="${name%%_*}"
      for icon in "$name" "$snap"; do
        if [ -e "$T/scalable/apps/$icon.svg" ]; then override "$src" "$icon"; break; fi
      done
    done
  fi
fi

# Apps without an icon in this theme: their own logo on a FrostedGlass tile
# (icons are taken from your system, nothing is downloaded)
if command -v python3 >/dev/null 2>&1; then
  echo "→ Placing the logos of apps without a FrostedGlass icon on tiles…"
  while IFS=$'\t' read -r kind a b; do
    if [ "$kind" = "OVERRIDE" ]; then override "$a" "$b"; else echo "$kind${a:+ $a}${b:+ $b}"; fi
  done < <($SUDO env HOME="$HOME" XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}" \
             python3 "$HERE/frostedglass_logo.py" theme "$T" auto "$SKIP" || true)
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    $SUDO gtk-update-icon-cache -q -f -t "$T" || true
  fi
else
  echo "→ python3 not found – apps without a FrostedGlass icon keep their original icon."
fi
if command -v update-desktop-database >/dev/null 2>&1; then update-desktop-database -q "$APPS" || true; fi

# hint about older versions of this theme (Tafla, MilkyGlass)
for old in "${XDG_DATA_HOME:-$HOME/.local/share}/icons/Tafla" /usr/share/icons/Tafla \
           "${XDG_DATA_HOME:-$HOME/.local/share}/icons/MilkyGlass" /usr/share/icons/MilkyGlass; do
  [ -d "$old" ] && echo "→ Note: an older version of this theme ($(basename "$old")) is still installed in $old – you can remove it."
done

echo
echo "Done. To change the options, run ./install.sh again;"
echo "to change only the \"Show Applications\" button, run ./change-button.sh."
echo "If some icons did not change, log out and log back in."
if [ "${RELOGIN_NOTE:-0}" = 1 ]; then
  echo
  echo "IMPORTANT: dynamic icons were selected – log out and log back in once to activate them."
  echo "Note: dynamic icons work in the standard GNOME dash, Ubuntu Dock / Dash to Dock and the app grid."
  echo "      In other panels, docks or launchers (e.g. Dash to Panel, Plank, third-party menus) they may not change."
fi
