# FrostedGlass 6.0.57: frosted milky-glass icon theme for GNOME

https://claude.ai/artifact/QpVMkkxsiGkGsXZZL3ep8A#top

An icon theme for Ubuntu 26.10 (GNOME 51). Every app icon is a
frosted, milky-glass tile: no glossy reflection, a fine grain, a soft glow along the edges,
a light inner shadow and a gentle reflection of light along the bottom edge. Folders come
in twenty color versions.

FrostedGlass was previously called **Tafla** (versions up to 4.9.13) and, in version 5.0.0,
**MilkyGlass**. Since version 6.0 the package has a single icon style (Frosted), four
"Show Applications" buttons, and apps without their own FrostedGlass icon automatically get
their logo on a FrostedGlass tile.

## Installation

```bash
tar xf frostedglass-icon-theme-6.0.57.tar.gz
cd frostedglass-icon-theme-6.0.57
./install.sh
```

The installer asks about:

1. **Folder color:** `blue`, `teal`, `green`, `yellow`, `orange`, `red`, `pink`,
   `purple`, `graphite` or `dark`. Every color also has a **yaru** version
   (e.g. `green-yaru`): the front cover is gray, the back cover and the symbol are colored.
   The Files app icon automatically gets the same color as the folders.
2. **"Show Applications" button** (in the dock and on the panel): `search-grid` (default – a search
   field above two rows of three tile shapes), `rocket` (a chubby rocket with a flame – colorful
   in the dock, a rocket symbol elsewhere), `dots` (3×3 grid of dots), `squircle` (3×3 grid of
   FrostedGlass tile shapes) or **your own SVG file**. Preview: `preview-buttons.png`.

You can also give the options right away, without questions:

```bash
./install.sh --folders=purple-yaru --button=rocket
./install.sh --button=~/Pictures/my-logo.svg
./install.sh -y                 # defaults: blue folders, search-grid button
./install.sh --system           # for all users (sudo)
./install.sh --list             # list of the variants
```

To change your choice, run `./install.sh` again. You can change just the button without
reinstalling: `./change-button.sh` (with a menu), `./change-button.sh rocket` or
`./change-button.sh file.svg`. A copy of this script is also in the installed theme
(`~/.local/share/icons/FrostedGlass/buttons/change-button.sh`).

If the button does not change, log out and log back in. If that does not help, run
`./change-button.sh --diagnose`. It shows the active icon theme, the button file, the dock
setting and other themes that have an icon with the same name.

Your own symbol: GNOME Shell recolors symbolic icons to a single color, so a colorful logo
on the panel becomes monochrome. In the dock, if the dock supports a custom icon, it keeps
its original colors. The current choice is saved in
`~/.local/share/icons/FrostedGlass/variant.conf`.

The installer enables the theme. If the dock has a custom-icon option, it also sets the
icon of the "Show Applications" button. It replaces the icons of App Center, Security
Center and Firmware Updater as well (these are snaps), and does the same for other snaps
that have an icon in the theme (e.g. Firefox, Thunderbird, Discord, Spotify). To skip this,
use `--no-snaps`.

If an older version of this theme (Tafla or MilkyGlass) is installed, the installer removes
its app shortcuts with replaced icons and tells you where the old theme folder is, so you can
delete it.

Previews: `preview-apps.png`, `preview-folders.png` and `preview-buttons.png`.

## Uninstalling

```bash
./uninstall.sh            # or: ./uninstall.sh --system
```

## What is inside

- `FrostedGlass/`: the theme – about 210 app icons available under about 790 names, blue
  folders, the trash, devices (HDD and SSD drives, network drives with a connection state,
  NAS, server, disk arrays, USB sticks, memory cards, CD/DVD/Blu-ray discs), more than
  120 file types under about 330 MIME names and the symbolic "Show Applications" button;
- `variants/folders/`: 20 folder icons × 20 versions (10 colors and 10 yaru versions);
- `variants/files/`: the Files app icon in each folder color (installed together with the folders);
- `variants/buttons/`: the "Show Applications" button symbols.

Missing icons (e.g. symbolic icons in toolbars) come from the Yaru and Adwaita themes.

## Apps without a FrostedGlass icon

Every installed app that has no icon in this theme automatically gets its own logo on a
FrostedGlass tile, so all icons in the app grid have the same shape. The installer takes
the icon the app itself installed on your system (hicolor, pixmaps, snap, Flatpak folders),
places it on a frosted-glass tile and adds a shadow. The script downloads nothing from the
internet. Apps that have a FrostedGlass icon always keep it.

The tile color is chosen to contrast with the logo: a complementary hue and the opposite
lightness (a light logo gets a darker tile, a dark logo a lighter one). Multicolor and
white logos get a graphite tile, dark gray ones a white tile. An icon that is already a
square is clipped to the tile shape.

    ./install.sh --skip=zotero           # Zotero keeps its original icon, without a tile

After installing a new app, run the installer again so that its icon gets a tile too.
This needs python3 with GdkPixbuf (present in every Ubuntu).

## The icons

- File types are frosted-glass sheets on a colored, rotated sheet. Archives (ZIP, TAR, TGZ,
  XZ, ZST, 7Z, RAR, BZ2) and install packages (DEB, RPM, Snap, Flatpak, AppImage, JAR, APK)
  are open boxes with a colored block – every type in a different color.
- An empty trash has a closed lid with a handle; in a full one a pile of crumpled paper
  pushes the lid up by 24°.
- App tiles have a "squircle" shape (a smooth rounding over
  about 35% of the side) and vivid, saturated diagonal gradients.
- Small glossy elements (window buttons, LEDs, dots) are made of frosted glass as well.
- Dark tiles (e.g. terminals) get a subtle light rim and are 2.5% larger, so they do not
  look smaller than light tiles.
- Some icons have a realistic object lying on the tile: KeePassXC (key), Text Editor and
  ArtCraft Brush (pencil), Loupe (magnifier), Builder (hammer), SystemRescue (wrench),
  LosslessCut and VidCutter (scissors), Eraser (eraser), Security Center (padlock).
- The theme covers GNOME and Ubuntu apps, their KDE counterparts (Dolphin, Konsole,
  Okular, Kate…) and popular third-party apps (browsers, messengers, graphics and video
  editors, system tools, AI assistants). Icon names include deb, Flatpak and Snap
  versions and older names.
- Icons for GenOffice (`genoffice`), Phonelane (`io.github.szon.Phonelane`), Instalator (`io.github.szon.Instalator`)
  and Liftpane (`io.github.szon.Liftpane`, plus `io.github.szon.Liftpane-down`).

Some icons of third-party apps use their logo shapes redrawn in the FrostedGlass style
(e.g. Firefox, Opera, Discord, Steam); others have their own FrostedGlass symbol.

## Static or dynamic icons

The installer asks whether you want **static** icons (default) or **dynamic** icons (`--icons=dynamic`).
Dynamic icons change while an app is running:
- Files – the folder is closed, and opens while Files is running;
- Camera – the LED is red, and turns green while the camera is running;
- Rhythmbox – a music note appears next to the speaker;
- Mixxx – the tonearm is parked beside the record, and moves onto it;
- Video player – the "play" sign turns into "pause";
- Transmission – the white arrow turns red;
- OBS Studio – the dark LED lights up red;
- Terminal – lines of output and a cursor appear under the prompt.
- Sound Recorder – a dark LED in the corner lights up red (the static icon has no LED).
Dynamic icons use a small GNOME Shell extension (`frostedglass-dynamic-icons`) that the installer copies and
enables for you – **log out and log back in once** afterwards to activate it.

Dynamic icons work in the standard GNOME dash, Ubuntu Dock / Dash to Dock and the app grid. In non-standard
panels, docks or launchers (e.g. Dash to Panel, Plank, third-party app menus) the icons may not change.

## License and disclaimer

FrostedGlass is free software, released under the GNU General Public License, version 3 (GPL-3.0) – see the `LICENSE` file. You may use, share and modify it under the terms of that license.

Application names, logos and trademarks shown on the icons belong to their respective owners; they are used only to identify the applications.

This is a hobby project. The author is not a professional graphic designer or programmer, and the theme is provided "as is", without any warranty. The author takes no responsibility for any damage or problems caused by installing or using it – please back up your system and use it at your own risk. The icon theme and its installer were created with the help of artificial intelligence.
