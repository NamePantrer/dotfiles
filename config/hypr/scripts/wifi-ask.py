#!/usr/bin/env python3
"""Masked Wi-Fi prompt. Writes a JSON result to the path given on the command line.

    wifi-ask.py psk SSID OUTFILE
    wifi-ask.py eap SSID OUTFILE

Exit 0 and {"ok": true, ...} on Connect. Exit 1 on cancel (no password printed).
The entry is a Gtk.Entry with visibility off, not the rofi Search field.
"""
import json
import os
import sys

import gi

gi.require_version("Gdk", "3.0")
gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, GLib, Gtk  # noqa: E402

HOME = os.path.expanduser("~")
PALETTE = os.path.join(HOME, ".config", "sakura", "palette.json")
FALLBACK = {
    "primary": "#f7b1de",
    "on_primary": "#4f1e42",
    "surface": "#181215",
    "surface_container_high": "#2f282c",
    "surface_container_highest": "#3b3337",
    "on_surface": "#eddfe4",
    "on_surface_variant": "#d3c2ca",
    "outline": "#9b8d94",
}


def load_palette():
    try:
        with open(PALETTE, encoding="utf-8") as fh:
            return {**FALLBACK, **json.load(fh)}
    except (OSError, ValueError):
        return dict(FALLBACK)


def css(p):
    return f"""
    window {{ background: {p['surface']}; }}
    label {{ color: {p['on_surface']}; }}
    label.dim {{ color: {p['on_surface_variant']}; font-size: 12px; }}
    entry {{
        background: {p['surface_container_high']};
        color: {p['on_surface']};
        caret-color: {p['primary']};
        border-radius: 10px;
        padding: 8px 10px;
        margin-top: 4px;
    }}
    button {{
        background: {p['surface_container_highest']};
        color: {p['on_surface']};
        border-radius: 999px;
        padding: 8px 18px;
        margin-left: 8px;
    }}
    button.suggested-action {{
        background: {p['primary']};
        color: {p['on_primary']};
    }}
    checkbutton label {{ color: {p['on_surface_variant']}; }}
    combobox box {{ background: {p['surface_container_high']}; color: {p['on_surface']}; }}
    """


class Ask(Gtk.Window):
    def __init__(self, mode, ssid, outfile):
        super().__init__(title="Wi-Fi")
        self.mode = mode
        self.ssid = ssid
        self.outfile = outfile
        self.result = {"ok": False}
        try:
            self.set_wmclass("sakura-wifi", "sakura-wifi")
        except (AttributeError, TypeError):
            pass
        self.set_default_size(440, 220 if mode == "psk" else 520)
        self.set_resizable(False)
        self.connect("destroy", Gtk.main_quit)
        self.connect("key-press-event", self.on_key)

        pal = load_palette()
        provider = Gtk.CssProvider()
        provider.load_from_data(css(pal).encode())
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.set_margin_top(18)
        box.set_margin_bottom(16)
        box.set_margin_start(18)
        box.set_margin_end(18)
        self.add(box)

        title = Gtk.Label(label=ssid, xalign=0)
        title.set_markup(f"<b>{GLib.markup_escape_text(ssid)}</b>")
        box.pack_start(title, False, False, 0)

        if mode == "psk":
            hint = Gtk.Label(label="Password", xalign=0)
            hint.get_style_context().add_class("dim")
            box.pack_start(hint, False, False, 0)
            self.password = self._entry(secret=True)
            box.pack_start(self.password, False, False, 0)
            self._reveal(box, self.password)
            self.password.connect("activate", lambda *_: self.submit())
        else:
            hint = Gtk.Label(xalign=0)
            hint.set_markup(
                '<span size="small">University / eduroam-style network.\n'
                "Default is PEAP with MSCHAPv2. Leave the certificate empty\n"
                "to use the system CA store.</span>"
            )
            hint.get_style_context().add_class("dim")
            box.pack_start(hint, False, False, 0)
            box.pack_start(self._label("Identity (student ID)"), False, False, 0)
            self.identity = self._entry(secret=False)
            box.pack_start(self.identity, False, False, 0)
            box.pack_start(self._label("Password"), False, False, 0)
            self.password = self._entry(secret=True)
            box.pack_start(self.password, False, False, 0)
            self._reveal(box, self.password)

            exp = Gtk.Expander(label="EAP method, certificate, domain")
            exp.get_style_context().add_class("dim")
            inner = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            inner.set_margin_top(8)
            exp.add(inner)
            box.pack_start(exp, False, False, 0)

            inner.pack_start(self._label("EAP method"), False, False, 0)
            self.eap = Gtk.ComboBoxText()
            self.eap.append("peap", "PEAP + MSCHAPv2")
            self.eap.append("ttls", "TTLS + MSCHAPv2")
            self.eap.set_active(0)
            inner.pack_start(self.eap, False, False, 0)
            inner.pack_start(self._label("Anonymous identity (optional)"), False, False, 0)
            self.anon = self._entry(secret=False)
            self.anon.set_placeholder_text("anonymous@university.edu")
            inner.pack_start(self.anon, False, False, 0)
            inner.pack_start(self._label("Domain suffix (optional)"), False, False, 0)
            self.domain = self._entry(secret=False)
            self.domain.set_placeholder_text("university.edu")
            inner.pack_start(self.domain, False, False, 0)
            inner.pack_start(self._label("CA certificate (optional)"), False, False, 0)
            self.ca = Gtk.FileChooserButton(title="CA certificate", action=Gtk.FileChooserAction.OPEN)
            inner.pack_start(self.ca, False, False, 0)
            self.password.connect("activate", lambda *_: self.submit())

        buttons = Gtk.Box(spacing=0)
        buttons.set_halign(Gtk.Align.END)
        buttons.set_margin_top(10)
        cancel = Gtk.Button(label="Cancel")
        cancel.connect("clicked", lambda *_: self.destroy())
        ok = Gtk.Button(label="Connect")
        ok.get_style_context().add_class("suggested-action")
        ok.connect("clicked", lambda *_: self.submit())
        buttons.pack_start(cancel, False, False, 0)
        buttons.pack_start(ok, False, False, 0)
        box.pack_start(buttons, False, False, 0)

    def _label(self, text):
        lab = Gtk.Label(label=text, xalign=0)
        lab.get_style_context().add_class("dim")
        return lab

    def _entry(self, secret):
        entry = Gtk.Entry()
        entry.set_visibility(not secret)
        if secret:
            entry.set_input_purpose(Gtk.InputPurpose.PASSWORD)
            entry.set_placeholder_text("Password")
        return entry

    def _reveal(self, box, entry):
        show = Gtk.CheckButton(label="Show password")
        show.connect("toggled", lambda b: entry.set_visibility(b.get_active()))
        box.pack_start(show, False, False, 0)

    def on_key(self, _w, event):
        if event.keyval == Gdk.KEY_Escape:
            self.destroy()
            return True
        return False

    def submit(self):
        password = self.password.get_text()
        if self.mode == "psk":
            if not password:
                return
            self.result = {"ok": True, "password": password}
        else:
            identity = self.identity.get_text().strip()
            if not identity or not password:
                return
            ca = self.ca.get_filename() or ""
            self.result = {
                "ok": True,
                "identity": identity,
                "password": password,
                "eap": self.eap.get_active_id() or "peap",
                "anonymous": self.anon.get_text().strip(),
                "domain": self.domain.get_text().strip(),
                "ca": ca,
            }
        fd = os.open(self.outfile, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(self.result, fh)
        self.destroy()


def main():
    if len(sys.argv) != 4 or sys.argv[1] not in ("psk", "eap"):
        print("usage: wifi-ask.py psk|eap SSID OUTFILE", file=sys.stderr)
        return 2
    GLib.set_prgname("sakura-wifi")
    win = Ask(sys.argv[1], sys.argv[2], sys.argv[3])
    win.show_all()
    if sys.argv[1] == "eap":
        win.identity.grab_focus()
    else:
        win.password.grab_focus()
    Gtk.main()
    return 0 if win.result.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())
