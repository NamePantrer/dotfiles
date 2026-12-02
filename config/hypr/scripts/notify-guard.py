#!/usr/bin/env python3
"""Keep swaync popups from piling up, and offer Clear all under the stack.

swaync's own timeout is the first dismiss (it pauses while the pointer is on
the popup). This process is the backstop: close anything still up after a few
more seconds, keep at most 4 popups, and show a "Clear all" pill just below
the stack. IDs arrive from sakura-notify-track.sh (one line per notification).
"""
import fcntl
import json
import os
import subprocess
import time

import gi

gi.require_version("Gdk", "3.0")
gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, GLib, Gtk  # noqa: E402

try:
    gi.require_version("GtkLayerShell", "0.1")
    from gi.repository import GtkLayerShell
    HAS_LAYER = True
except (ValueError, ImportError):
    HAS_LAYER = False

HOME = os.path.expanduser("~")
RUNTIME = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sakura")
EVENTS = os.path.join(RUNTIME, "notify.events")
PALETTE = os.path.join(HOME, ".config", "sakura", "palette.json")
# A little longer than swaync's own timeout, so an untouched popup is already
# gone and a hovered one still has a hard stop. Critical is not infinite.
LIMITS = {"low": 8, "normal": 10, "critical": 14}
MAX_VISIBLE = 4
# Real popups are about 72 px, plus a small gap. Used only when hyprctl
# cannot see the swaync notification layer.
POPUP_H = 72
POPUP_GAP = 8
STEP = POPUP_H + POPUP_GAP
BASE = 52
PILL_GAP = 8

FALLBACK = {"primary": "#f7b1de", "on_primary": "#4f1e42", "surface": "#181215", "on_surface": "#eddfe4"}


def layer_surfaces(data):
    if not isinstance(data, dict):
        return
    for monitor in data.values():
        if not isinstance(monitor, dict):
            continue
        levels = monitor.get("levels", monitor)
        if not isinstance(levels, dict):
            continue
        for surfaces in levels.values():
            if isinstance(surfaces, dict):
                surfaces = [surfaces]
            if not isinstance(surfaces, list):
                continue
            for surface in surfaces:
                if isinstance(surface, dict):
                    yield surface


def notification_bottom():
    """Bottom of the swaync popup stack, in pixels from the top of the output.

    None when hyprctl cannot see that layer. The Clear-all pill is a separate
    surface (namespace sakura-clear) and is not included.
    """
    try:
        out = subprocess.run(
            ["hyprctl", "layers", "-j"],
            check=False, capture_output=True, text=True, timeout=1,
        )
        data = json.loads(out.stdout or "")
    except (OSError, subprocess.SubprocessError, ValueError):
        return None
    bottoms = []
    for surface in layer_surfaces(data):
        ns = str(surface.get("namespace") or "")
        if ns != "swaync-notification-window" and not ns.startswith("swaync-notification"):
            continue
        try:
            y = int(surface.get("y", 0))
            h = int(surface.get("h", 0))
        except (TypeError, ValueError):
            continue
        if h < 50:
            continue
        bottoms.append(y + h)
    return max(bottoms) if bottoms else None


def palette():
    try:
        with open(PALETTE, encoding="utf-8") as fh:
            return {**FALLBACK, **json.load(fh)}
    except (OSError, ValueError):
        return dict(FALLBACK)


def close_id(nid):
    try:
        subprocess.run(
            [
                "gdbus", "call", "--session",
                "--dest", "org.freedesktop.Notifications",
                "--object-path", "/org/freedesktop/Notifications",
                "--method", "org.freedesktop.Notifications.CloseNotification",
                str(int(nid)),
            ],
            check=False, capture_output=True, timeout=2,
        )
    except (OSError, subprocess.SubprocessError, ValueError):
        pass


class Guard:
    def __init__(self):
        os.makedirs(RUNTIME, exist_ok=True)
        self.open = {}  # id -> (ts, urgency)
        self.win = None
        self._build()
        GLib.timeout_add(400, self.tick)

    def _build(self):
        p = palette()
        self.win = Gtk.Window()
        GLib.set_prgname("sakura-clear")
        if HAS_LAYER:
            GtkLayerShell.init_for_window(self.win)
            if hasattr(GtkLayerShell, "set_namespace"):
                GtkLayerShell.set_namespace(self.win, "sakura-clear")
            GtkLayerShell.set_layer(self.win, GtkLayerShell.Layer.OVERLAY)
            GtkLayerShell.set_anchor(self.win, GtkLayerShell.Edge.TOP, True)
            GtkLayerShell.set_anchor(self.win, GtkLayerShell.Edge.RIGHT, True)
            GtkLayerShell.set_margin(self.win, GtkLayerShell.Edge.RIGHT, 14)
            GtkLayerShell.set_margin(self.win, GtkLayerShell.Edge.TOP, BASE)
            GtkLayerShell.set_exclusive_zone(self.win, 0)
            GtkLayerShell.set_keyboard_mode(self.win, GtkLayerShell.KeyboardMode.NONE)
        self.win.set_decorated(False)
        btn = Gtk.Button(label="Clear all")
        btn.connect("clicked", lambda *_: self.clear_all())
        self.win.add(btn)
        css = f"""
        button {{
            background: {p['surface']};
            color: {p['on_surface']};
            border: 1px solid {p['primary']};
            border-radius: 999px;
            padding: 6px 16px;
            font-weight: 600;
        }}
        button:hover {{ background: {p['primary']}; color: {p['on_primary']}; }}
        """
        provider = Gtk.CssProvider()
        provider.load_from_data(css.encode())
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

    def live_count(self):
        try:
            out = subprocess.run(
                ["swaync-client", "-n"], check=False, capture_output=True, text=True, timeout=1,
            )
            return max(0, int((out.stdout or "0").strip() or 0))
        except (OSError, subprocess.SubprocessError, ValueError):
            return len(self.open)

    def place(self):
        n = self.live_count()
        if n == 0:
            self.open.clear()
        n = min(n, MAX_VISIBLE)
        if HAS_LAYER and self.win is not None:
            bottom = notification_bottom() if n else None
            if bottom is None:
                top = BASE + n * STEP
            else:
                top = bottom + PILL_GAP
            GtkLayerShell.set_margin(self.win, GtkLayerShell.Edge.TOP, top)
        if n > 0:
            self.win.show_all()
        else:
            self.win.hide()

    def ingest(self):
        lines = []
        try:
            lockfd = os.open(os.path.join(RUNTIME, "notify.lock"), os.O_RDWR | os.O_CREAT, 0o644)
        except OSError:
            return
        try:
            fcntl.flock(lockfd, fcntl.LOCK_EX)
            try:
                with open(EVENTS, encoding="utf-8") as fh:
                    lines = fh.readlines()
                open(EVENTS, "w", encoding="utf-8").close()
            except OSError:
                lines = []
        finally:
            fcntl.flock(lockfd, fcntl.LOCK_UN)
            os.close(lockfd)
        for line in lines:
            parts = line.split()
            if len(parts) < 3:
                continue
            try:
                nid = int(parts[0])
                ts = int(parts[2])
            except ValueError:
                continue
            if nid <= 0:
                continue
            urg = parts[1].lower()
            if urg not in LIMITS:
                urg = "normal"
            self.open[nid] = (ts, urg)

    def enforce(self):
        now = time.time()
        stale = [i for i, (ts, urg) in self.open.items() if now - ts >= LIMITS.get(urg, 10)]
        for nid in stale:
            close_id(nid)
            self.open.pop(nid, None)
        if len(self.open) > MAX_VISIBLE:
            oldest = sorted(self.open.items(), key=lambda kv: kv[1][0])
            for nid, _ in oldest[: len(self.open) - MAX_VISIBLE]:
                close_id(nid)
                self.open.pop(nid, None)

    def clear_all(self):
        subprocess.run(["swaync-client", "-C", "-sw"], check=False, capture_output=True)
        self.open.clear()
        self.place()

    def tick(self):
        self.ingest()
        self.enforce()
        self.place()
        return True


def main():
    guard = Guard()
    Gtk.main()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
