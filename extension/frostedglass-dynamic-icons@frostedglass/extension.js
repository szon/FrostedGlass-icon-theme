// FrostedGlass dynamic icons: while an app is running, its icon (in the dash, the dock and the app grid)
// is replaced with the "<icon>-running" variant from the icon theme, if the theme has one
// (Files: open folder, Camera: green LED). When the app closes, the normal icon comes back.
import Gio from 'gi://Gio';
import St from 'gi://St';
import Shell from 'gi://Shell';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class DynamicIconsExtension extends Extension {
    enable() {
        let theme = null;
        try {
            theme = new St.IconTheme();
        } catch (e) {
            logError(e);
        }
        this._theme = theme;
        // without the theme object we assume the variant exists – St.Icon falls back to the normal icon anyway
        const hasIcon = name => {
            try {
                return theme ? theme.has_icon(name) : true;
            } catch (e) {
                return true;
            }
        };
        const runningName = app => {
            if (app.get_state() !== Shell.AppState.RUNNING)
                return null;
            const icon = app.get_app_info()?.get_icon();
            if (!(icon instanceof Gio.ThemedIcon))
                return null;
            const base = icon.get_names()[0];
            return hasIcon(`${base}-running`) ? [`${base}-running`, base] : null;
        };
        this._runningName = runningName;

        const proto = Shell.App.prototype;
        this._orig = proto.create_icon_texture;
        const orig = this._orig;
        proto.create_icon_texture = function (size) {
            const names = runningName(this);
            if (names)
                return new St.Icon({gicon: new Gio.ThemedIcon({names}), icon_size: size});
            return orig.call(this, size);
        };

        this._appSys = Shell.AppSystem.get_default();
        this._sig = this._appSys.connect('app-state-changed', (_sys, app) => {
            const icon = app.get_app_info()?.get_icon();
            if (icon instanceof Gio.ThemedIcon && hasIcon(`${icon.get_names()[0]}-running`))
                this._refresh(app);
        });
        for (const app of this._appSys.get_running())
            this._refresh(app);
    }

    disable() {
        if (this._sig)
            this._appSys.disconnect(this._sig);
        this._sig = null;
        if (this._orig)
            Shell.App.prototype.create_icon_texture = this._orig;
        this._orig = null;
        for (const app of Shell.AppSystem.get_default().get_running())
            this._refresh(app);
        this._theme = null;
    }

    // Recreates the icons of every launcher (dash, Ubuntu Dock / Dash to Dock, app grid) that shows this app.
    _refresh(app) {
        const walk = actor => {
            if (actor.app === app && actor.icon && typeof actor.icon.update === 'function') {
                try {
                    actor.icon.update();
                } catch (e) {
                    logError(e);
                }
            }
            for (const child of actor.get_children())
                walk(child);
        };
        try {
            walk(Main.layoutManager.uiGroup);
        } catch (e) {
            logError(e);
        }
    }
}
