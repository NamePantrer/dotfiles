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
# A card is about 72 px plus an 8 px gap. The swaync notification layer is
# the whole output below the bar (hundreds of pixels tall), so its height
# is not the stack. Place the pill at BASE + n*STEP and keep it on screen.
STEP = 80
PILL_H = 40
# swaync anchors the notification window to the top of the output with no
# margin of its own. The bar's exclusive zone is the top inset the cards
# actually start under (waybar margin-top + height = 44 on this panel).
BASE_FALLBACK = 44

FALLBACK = {"primary": "#f7b1de", "on_primary": "#4f1e42", "surface": "#181215", "on_surface": "#eddfe4"}


def load_jsonc(path):
    lines = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            if line.lstrip().startswith("//"):
                continue
            lines.append(line)
    return json.loads("".join(lines))


def stack_origin():
    """Top of the first popup, in pixels. Read from the bar config, which is
    the inset swaync's top-anchored window is pushed down by."""
    path = os.path.join(HOME, ".config/waybar/config.jsonc")
    try:
        cfg = load_jsonc(path)
        return int(cfg.get("margin-top", 0)) + int(cfg.get("height", 0))
    except (OSError, ValueError, TypeError):
        return BASE_FALLBACK


def screen_height():
    screen = Gdk.Screen.get_default()
    if screen is None:
        return 1080
    return max(1, int(screen.get_height()))


def pill_top(count):
    n = max(0, min(int(count), MAX_VISIBLE))
    top = stack_origin() + n * STEP
    limit = screen_height() - PILL_H - 4
    if limit < 0:
        limit = 0
    return max(0, min(top, limit))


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
            GtkLayerShell.set_margin(self.win, GtkLayerShell.Edge.TOP, stack_origin())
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
        # swaync-client -c prints the notification count. -n is not a flag.
        try:
            out = subprocess.run(
                ["swaync-client", "-c"], check=False, capture_output=True, text=True, timeout=1,
            )
            nums = [int(part) for part in (out.stdout or "").split() if part.isdigit()]
            if nums:
                return max(0, nums[-1])
        except (OSError, subprocess.SubprocessError, ValueError):
            pass
        return len(self.open)

    def place(self):
        n = self.live_count()
        if n == 0:
            self.open.clear()
        n = min(n, MAX_VISIBLE)
        if HAS_LAYER and self.win is not None:
            GtkLayerShell.set_margin(self.win, GtkLayerShell.Edge.TOP, pill_top(n))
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
