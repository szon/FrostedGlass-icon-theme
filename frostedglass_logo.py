#!/usr/bin/env python3
"""FrostedGlass: places an app's original icon (the logo from your system) on a FrostedGlass tile.

The tool contains no logos – it takes the icon the app itself installed on your
system (SVG or PNG) and embeds it in a new SVG file with a frosted milky-glass tile
and a soft shadow.

Usage:  frostedglass_logo.py INPUT.svg|png OUTPUT.svg [--background contrast|auto|light|dark|color]
        frostedglass_logo.py theme THEME_DIR [auto|none] [skip1,skip2]
        (auto – every installed app that has no icon in the theme gets its own logo on a FrostedGlass tile)
"""
import base64, colorsys, io, math, os, subprocess, sys

# ------------------------------------------------------------------ tile shape
SQ_R, SQ_N = 0.352, 2.9          # squircle shape of the tiles

def squircle_d(x, y, w, h, frac=SQ_R, n=SQ_N, steps=18):
    R = frac * min(w, h); e = 2.0 / n; pts = []
    for cx, cy, a0 in ((x+R, y+R, 180), (x+w-R, y+R, 270), (x+w-R, y+h-R, 0), (x+R, y+h-R, 90)):
        for i in range(steps + 1):
            t = math.radians(a0 + 90 * i / steps); c, s = math.cos(t), math.sin(t)
            pts.append(f"{cx + R*math.copysign(abs(c)**e, c):.2f} {cy + R*math.copysign(abs(s)**e, s):.2f}")
    return "M" + " L".join(pts) + " Z"

TILE = squircle_d(8, 6, 112, 112)

# ------------------------------------------------------------------ reading pixels
def _pixels(path, size=64):
    """Returns a list of (r,g,b,a) 0–255 of the image scaled to size×size."""
    try:   # on a GNOME desktop: GdkPixbuf (present in every Ubuntu installation)
        import gi
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        pb = GdkPixbuf.Pixbuf.new_from_file_at_scale(path, size, size, False)
        if not pb.get_has_alpha():
            pb = pb.add_alpha(False, 0, 0, 0)
        data, rs = pb.get_pixels(), pb.get_rowstride()
        return [tuple(data[y*rs + x*4: y*rs + x*4 + 4]) for y in range(size) for x in range(size)]
    except Exception:
        from PIL import Image
        if path.lower().endswith(".svg"):
            raw = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), path],
                                 capture_output=True, check=True).stdout
            im = Image.open(io.BytesIO(raw))
        else:
            im = Image.open(path)
        im = im.convert("RGBA").resize((size, size))
        get = getattr(im, "get_flattened_data", None) or im.getdata
        return list(get())

def analyze(path, size=64):
    px = _pixels(path, size)
    A = lambda x, y: px[y*size + x][3]
    xs = [i % size for i, p in enumerate(px) if p[3] > 24]
    ys = [i // size for i, p in enumerate(px) if p[3] > 24]
    if not xs:
        return None
    bbox = (min(xs) / size, min(ys) / size, (max(xs) + 1) / size, (max(ys) + 1) / size)
    cover = len(xs) / (size * size)
    m = int(size * 0.04)
    edges = [A(size//2, m), A(size//2, size-1-m), A(m, size//2), A(size-1-m, size//2)]
    full = cover > 0.80 and min(edges) > 200           # the icon is already a tile itself
    # dominant color: average weighted by saturation
    sw = sr = sg = sb = 0.0; lum = 0.0; n = 0; psat = 0.0
    for r, g, b, a in px:
        if a < 128: continue
        h, l, s = colorsys.rgb_to_hls(r/255, g/255, b/255)
        psat += s
        w = 0.05 + s
        sr += r*w; sg += g*w; sb += b*w; sw += w; lum += l; n += 1
    dom = (sr/sw/255, sg/sw/255, sb/sw/255) if sw else (0.5, 0.5, 0.5)
    h, l, s = colorsys.rgb_to_hls(*dom)
    return dict(bbox=bbox, full=full, hue=h, sat=s, light=l, mean_l=lum/max(n, 1), pix_sat=psat/max(n, 1))

def _hex(rgb):
    return "#%02X%02X%02X" % tuple(round(max(0, min(1, v)) * 255) for v in rgb)

def _hls(h, l, s):
    return _hex(colorsys.hls_to_rgb(h, max(0, min(1, l)), max(0, min(1, s))))

def contrast_tile(info):
    """Tile color contrasting with the logo: complementary hue and opposite lightness."""
    h, s, l, ml = info["hue"], info["sat"], info["light"], info["mean_l"]
    if s >= 0.3:                                    # logo clearly in one color
        tl = 0.33 if ml > 0.55 else 0.60            # light logo → dark tile and vice versa
        th = (h + 0.5) % 1.0
        return _hls(th, tl + 0.09, 0.80), _hls(th, tl - 0.09, 0.85)
    if info["pix_sat"] > 0.35:                      # multicolor logo → graphite
        return "#4A505E", "#1C1F26"
    if ml > 0.6:                                    # gray/white logo → dark tile
        return "#3F4757", "#151922"
    return "#FFFFFF", "#DDE2EA"                     # dark gray logo → white tile

# ------------------------------------------------------------------ building the SVG
def build(path, variant="matte", tlo="kontrast"):
    info = analyze(path)
    if info is None:
        raise SystemExit(f"empty icon: {path}")
    mime = "image/svg+xml" if path.lower().endswith(".svg") else "image/png"
    with open(path, "rb") as f:
        uri = f"data:{mime};base64," + base64.b64encode(f.read()).decode()
    h, s = info["hue"], info["sat"]
    x0, y0, x1, y1 = info["bbox"]

    if info["full"]:
        # the whole icon is a tile: clip it to the squircle, slightly enlarged
        bw, bh = x1 - x0, y1 - y0
        k = 112 * 1.04 / max(bw, bh)
        W = k; X = 64 - (x0 + bw/2) * k; Y = 62 - (y0 + bh/2) * k
        bg = ""
        logo = f'<image x="{X:.2f}" y="{Y:.2f}" width="{W:.2f}" height="{W:.2f}" href="{uri}" xlink:href="{uri}" preserveAspectRatio="none" clip-path="url(#tl)"/>'
        top_sheen, rim = 0.16, 0.45
        glow = ""
    else:
        if tlo == "kolor" and s < 0.3:      # gray or multicolor logo: a colored background makes no sense
            tlo = "auto"
        if tlo == "auto":
            tlo = "ciemne" if (info["mean_l"] > 0.82 and s < 0.25) else "jasne"
        if tlo == "kontrast":
            A, B = contrast_tile(info)
        elif tlo == "ciemne":
            A, B = "#4A505E", "#1C1F26"
        elif tlo == "kolor":
            A, B = _hls(h, 0.62, min(1, s + 0.18)), _hls(h, 0.40, min(1, s + 0.18))
        else:   # light: white with a slight tint of the logo
            A, B = "#FFFFFF", _hls(h, 0.90, 0.30 if s > 0.15 else 0.08)
        light_tile = A.upper() == "#FFFFFF"
        bg = f'<path d="{TILE}" fill="url(#bg)"/>'
        # logo: the longest side of its bounds = 62% of the tile, centered
        bw, bh = x1 - x0, y1 - y0
        k = 112 * 0.62 / max(bw, bh)
        W = k; X = 64 - (x0 + bw/2) * k; Y = 62 - (y0 + bh/2) * k
        img = f'<image x="{X:.2f}" y="{Y:.2f}" width="{W:.2f}" height="{W:.2f}" href="{uri}" xlink:href="{uri}" preserveAspectRatio="none"'
        glow = (f'<g clip-path="url(#tl)" opacity="0.45">{img} filter="url(#glow)" transform="translate(0 4)"/></g>'
                if variant in ("szklo", "matte") else "")
        logo = (f'{img} filter="url(#lg)"/>'
                f'<g mask="url(#lm)"><rect x="8" y="6" width="112" height="112" fill="url(#gloss)"/></g>')
        mask = f'<mask id="lm" maskUnits="userSpaceOnUse" x="0" y="0" width="128" height="128">{img} filter="url(#white)"/></mask>'
        top_sheen, rim = (0.10, 0.6) if light_tile else (0.16, 0.45)
    defs_bg = "" if info["full"] else f'<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{A}"/><stop offset="1" stop-color="{B}"/></linearGradient>{mask}'
    shadow_fill = "#ffffff" if info["full"] else B

    roll = ""
    if variant == "keycap":                    # smooth solid tile like a calculator key: no sheen, thin light rim
        top_sheen, rim = 0.0, 0.45
    if variant == "matte":
        top_sheen, rim = 0.0, 0.3
        C = "translate(64 62) scale({k}) translate(-64 -62)"
        roll = (f'<g clip-path="url(#tl)"><rect x="0" y="0" width="128" height="128" fill="url(#mDiff)"/>'
                f'<rect x="8" y="6" width="112" height="112" filter="url(#mN)" opacity="0.05"/>'
                f'<path d="{TILE}" transform="{C.format(k=1.06)}" fill="none" stroke="url(#mSh)" stroke-width="15.7" filter="url(#mB4)"/>'
                f'<path d="{TILE}" transform="{C.format(k=1.02)}" fill="none" stroke="url(#mGlow)" stroke-width="6.7" filter="url(#mB2)"/>'
                f'<path d="{TILE}" transform="{C.format(k=0.99)}" fill="none" stroke="url(#mRim)" stroke-width="1"/></g>')
    if variant == "szklo":
        roll = (f'<g clip-path="url(#tl)"><path d="{TILE}" fill="none" stroke="url(#roll)" stroke-width="3.8" filter="url(#soft)"/>'
                f'<path d="{squircle_d(8.7, 7, 110.6, 110.6)}" fill="none" stroke="url(#spec)" stroke-width="0.8"/></g>')

    return f'''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="128" height="128" viewBox="0 0 128 128">
<defs>
{defs_bg}
<clipPath id="tl"><path d="{TILE}"/></clipPath>
<linearGradient id="mRim" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.95"/><stop offset="0.45" stop-color="#ffffff" stop-opacity="0.35"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.12"/></linearGradient>
<linearGradient id="mGlow" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.85"/><stop offset="0.5" stop-color="#ffffff" stop-opacity="0.1"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.3"/></linearGradient>
<linearGradient id="mSh" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#000000" stop-opacity="0"/><stop offset="0.55" stop-color="#000000" stop-opacity="0.04"/><stop offset="1" stop-color="#000000" stop-opacity="0.18"/></linearGradient>
<radialGradient id="mDiff" gradientUnits="userSpaceOnUse" cx="41.6" cy="30.6" r="106"><stop offset="0" stop-color="#ffffff" stop-opacity="0.13"/><stop offset="0.6" stop-color="#ffffff" stop-opacity="0.04"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>
<filter id="mB4" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="4.3"/></filter>
<filter id="mB2" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="1.6"/></filter>
<filter id="mN" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="1" numOctaves="2" seed="7" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 1.6 -0.55"/></filter>
<linearGradient id="gloss" gradientUnits="userSpaceOnUse" x1="0" y1="20" x2="0" y2="80"><stop offset="0" stop-color="#ffffff" stop-opacity="{0.42 if variant == "szklo" else (0.16 if variant == "matte" else 0.28)}"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></linearGradient>
<linearGradient id="roll" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.85"/><stop offset="0.5" stop-color="#ffffff" stop-opacity="0.35"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.25"/></linearGradient>
<linearGradient id="spec" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.9"/><stop offset="0.25" stop-color="#ffffff" stop-opacity="0"/></linearGradient>
<filter id="ds" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="2.4" stdDeviation="2.8" flood-color="#141830" flood-opacity="0.30"/></filter>
<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="0.8"/></filter>
<filter id="glow" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="5"/></filter>
<filter id="white" x="-5%" y="-5%" width="110%" height="110%"><feColorMatrix type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 1 0"/></filter>
<filter id="lg" x="-30%" y="-30%" width="160%" height="160%">
 <feOffset in="SourceAlpha" dy="1.4" result="o"/><feComposite in="SourceAlpha" in2="o" operator="out" result="edge"/>
 <feGaussianBlur in="edge" stdDeviation="0.5" result="eb"/><feFlood flood-color="#ffffff" flood-opacity="0.75"/><feComposite in2="eb" operator="in" result="hl"/>
 <feComposite in="hl" in2="SourceAlpha" operator="in" result="hl2"/>
 <feDropShadow in="SourceGraphic" dx="0" dy="1.8" stdDeviation="2" flood-color="#000000" flood-opacity="0.22" result="sh"/>
 <feMerge><feMergeNode in="sh"/><feMergeNode in="hl2"/></feMerge>
</filter>
</defs>
<path d="{TILE}" fill="{shadow_fill}" filter="url(#ds)"/>
{bg}
{glow}
<g clip-path="url(#tl)"><ellipse cx="64" cy="12" rx="52" ry="27" fill="#ffffff" opacity="{top_sheen}"/></g>
{logo}
{roll}
<path d="{squircle_d(8.8, 6.8, 110.4, 110.4)}" fill="none" stroke="#ffffff" stroke-opacity="{rim}" stroke-width="1.5"/>
<path d="{squircle_d(8.15, 6.15, 111.7, 111.7)}" fill="none" stroke="#000000" stroke-opacity="0.14" stroke-width="0.45"/>
</svg>
'''


BG_EN = {"contrast": "kontrast", "light": "jasne", "dark": "ciemne", "color": "kolor"}

# ------------------------------------------------------------------ working on installed apps
HOME = os.path.expanduser("~")
DATA = os.environ.get("XDG_DATA_HOME", os.path.join(HOME, ".local/share"))
DESKTOP_DIRS = ["/usr/share/applications", "/usr/local/share/applications",
                "/var/lib/snapd/desktop/applications",
                "/var/lib/flatpak/exports/share/applications",
                os.path.join(DATA, "flatpak/exports/share/applications"),
                os.path.join(DATA, "applications")]
ICON_ROOTS = [os.path.join(DATA, "icons/hicolor"), os.path.join(HOME, ".icons/hicolor"),
              "/usr/local/share/icons/hicolor", "/usr/share/icons/hicolor",
              "/var/lib/flatpak/exports/share/icons/hicolor",
              os.path.join(DATA, "flatpak/exports/share/icons/hicolor")]
PIXMAPS = ["/usr/share/pixmaps", "/var/lib/snapd/desktop/icons"]
SIZES = ["512x512", "256x256", "192x192", "128x128", "96x96", "72x72", "64x64", "48x48"]
def read_desktop(path):
    d = {}
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            sect = None
            for line in f:
                line = line.strip()
                if line.startswith("["):
                    sect = line; continue
                if sect == "[Desktop Entry]" and "=" in line:
                    k, v = line.split("=", 1)
                    d.setdefault(k.strip(), v.strip())
    except OSError:
        pass
    return d

def find_original(icon):
    """Path to the original app icon (hicolor/pixmaps/absolute path)."""
    if not icon:
        return None
    if icon.startswith("/"):
        if os.path.isfile(icon) and icon.lower().endswith((".svg", ".png")):
            return icon
        base = os.path.splitext(icon)[0]
        for ext in (".svg", ".png"):
            if os.path.isfile(base + ext):
                return base + ext
        return None
    for root in ICON_ROOTS:
        p = os.path.join(root, "scalable/apps", icon + ".svg")
        if os.path.isfile(p):
            return p
    for root in ICON_ROOTS:
        for sz in SIZES:
            p = os.path.join(root, sz, "apps", icon + ".png")
            if os.path.isfile(p):
                return p
    for d in PIXMAPS:
        for ext in (".svg", ".png"):
            p = os.path.join(d, icon + ext)
            if os.path.isfile(p):
                return p
    return None

def plain_svg(path):
    """Just the original icon, without a tile (for --skip)."""
    mime = "image/svg+xml" if path.lower().endswith(".svg") else "image/png"
    with open(path, "rb") as f:
        uri = f"data:{mime};base64," + base64.b64encode(f.read()).decode()
    return ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            'width="128" height="128" viewBox="0 0 128 128">'
            f'<image width="128" height="128" href="{uri}" xlink:href="{uri}"/></svg>\n')

def read_list(path):
    """logo-apps.list → set of identifiers."""
    ids = set()
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.split("#", 1)[0].strip()
                if "|" in line:
                    ids.update(line.split("|", 1)[1].split())
    except OSError:
        pass
    return ids

def theme_mode(theme, mode, variant, skip, out_overrides, list_file=None):
    """Processes installed apps. mode: auto (apps without an icon in the theme) | none | name1,name2."""
    apps = os.path.join(theme, "scalable", "apps")
    user_apps = os.path.join(DATA, "applications")
    wanted = set()
    auto = "auto" in mode.split(",")
    for m in mode.split(","):
        if m == "known":
            wanted |= read_list(list_file or os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo-apps.list"))
        elif m and m != "none":
            wanted.add(m)
    skip = set(x for x in skip.split(",") if x)
    seen, jobs = set(), []
    for d in DESKTOP_DIRS:
        if not os.path.isdir(d):
            continue
        for fn in sorted(os.listdir(d)):
            if not fn.endswith(".desktop") or fn in seen:
                continue
            src = os.path.join(d, fn)
            de = read_desktop(src)
            if d == user_apps and de.get("X-FrostedGlass") == "true":
                continue                       # our copy – the original is in a system folder
            if de.get("NoDisplay") == "true" or de.get("Hidden") == "true" or not de.get("Icon"):
                continue
            seen.add(fn)
            app_id = fn[:-8]
            icon = de["Icon"]
            # icon name the app actually uses (our .desktop copy takes precedence)
            ov = os.path.join(user_apps, fn)
            used = read_desktop(ov).get("Icon", icon) if os.path.isfile(ov) and read_desktop(ov).get("X-FrostedGlass") == "true" else icon
            short = app_id.split("_")[0]
            names = {app_id, short, icon, used, os.path.basename(icon).rsplit(".", 1)[0]}
            in_theme = (not used.startswith("/")) and os.path.lexists(os.path.join(apps, used + ".svg"))
            if names & skip:
                action = "skip"
            elif names & wanted or (auto and not in_theme):
                action = "logo"
            else:
                action = None
            if action:
                jobs.append((action, src, app_id, icon, used))
    # file names we will overwrite; links of other apps to them are replaced with copies
    targets = {}
    for action, src, app_id, icon, used in jobs:
        orig = find_original(icon)
        if not orig:
            continue
        name = used if not used.startswith("/") else "frostedglass-logo-" + app_id
        targets[name] = (action, orig, src)
    if targets:
        for fn in os.listdir(apps):
            p = os.path.join(apps, fn)
            if os.path.islink(p) and fn[:-4] not in targets and os.readlink(p)[:-4] in targets:
                real = os.path.realpath(p)
                os.remove(p)
                with open(real, "rb") as a, open(p, "wb") as b:
                    b.write(a.read())
    done = 0
    for name, (action, orig, src) in sorted(targets.items()):
        try:
            svg = plain_svg(orig) if action == "skip" else build(orig, variant)
        except Exception as e:                  # broken icon – leave it as it was
            print(f"skipped {name}: {e}", file=sys.stderr)
            continue
        p = os.path.join(apps, name + ".svg")
        if os.path.lexists(p):
            os.remove(p)
        with open(p, "w") as f:
            f.write(svg)
        done += 1
        if name.startswith("frostedglass-logo-"):
            out_overrides.append((src, name))
        print(f"→ {'Original icon' if action == 'skip' else 'Logo on a tile'}: {name}")
    return done

if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] == "theme":
        # frostedglass_logo.py theme THEME_DIR MODE [SKIP] – prints at the end lines
        # "OVERRIDE<TAB>file.desktop<TAB>icon_name" for apps whose icon is a path
        theme, mode = args[1], args[2]
        skip = args[3] if len(args) > 3 else ""
        variant = "matte"                       # v6.0.0: only the Frosted style
        ovs = []
        n = theme_mode(theme, mode, variant, skip, ovs)
        for src, name in ovs:
            print(f"OVERRIDE\t{src}\t{name}")
        print(f"→ Icons with a real logo: {n}")
        sys.exit(0)
    opt = {"--variant": "matte", "--background": "contrast"}
    pos = []
    i = 0
    while i < len(args):
        if args[i] in opt:
            opt[args[i]] = args[i+1]; i += 2
        else:
            pos.append(args[i]); i += 1
    if len(pos) != 2:
        print(__doc__); sys.exit(1)
    with open(pos[1], "w") as f:
        f.write(build(pos[0], opt["--variant"], BG_EN.get(opt["--background"], opt["--background"])))
