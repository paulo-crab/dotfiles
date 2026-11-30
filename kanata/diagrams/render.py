#!/usr/bin/env python3
"""Render the current Kanata keymap as editable SVG keyboard diagrams."""

from dataclasses import dataclass
from html import escape
from pathlib import Path


OUT = Path(__file__).resolve().parent
WIDTH, HEIGHT = 1360, 810
KEY_H = 68
STEP = 78

COLORS = {
    "plain": ("#F0F3F5", "#CFD8DD", "#263448"),
    "modifier": ("#E9E2FB", "#AA94DA", "#433268"),
    "nav": ("#DDF2EA", "#86C5AD", "#1E604D"),
    "edit": ("#FFE3DE", "#E3A49B", "#8B3E39"),
    "layer": ("#FFEBC1", "#E0BE6D", "#70561C"),
    "number": ("#DCEBFF", "#8EB4E4", "#244F81"),
    "symbol": ("#E5E7FA", "#A2A7D7", "#414880"),
    "swedish": ("#DAF0F3", "#7CBAC4", "#235C66"),
    "off": ("#424B5D", "#354052", "#FFFFFF"),
}


@dataclass(frozen=True)
class Position:
    x: int
    y: int
    w: int
    label: str
    optional: bool = False


@dataclass(frozen=True)
class Action:
    main: str
    kind: str
    sub: str = ""
    shift: str = ""


def build_positions():
    keys = {}

    def put(name, x, y, w, label=None, optional=False):
        keys[name] = Position(x, y, w, label or name, optional)

    y = 215
    put("grave", 68, y, 72, "§ / `")
    for i, name in enumerate("1234567890"):
        put(name, 146 + STEP * i, y, 72)
    put("minus", 926, y, 72, "-")
    put("equal", 1004, y, 72, "=")
    put("backspace", 1082, y, 190, "Backspace")

    y = 294
    put("tab", 68, y, 110, "Tab")
    for i, name in enumerate("qwertyuiop"):
        put(name, 186 + STEP * i, y, 72, name.upper())
    for i, (name, label) in enumerate((("lbrack", "["), ("rbrack", "]"), ("bslash", "\\"))):
        put(name, 966 + STEP * i, y, 72, label)

    y = 373
    put("caps", 68, y, 130, "Caps")
    for i, name in enumerate("asdfghjkl"):
        put(name, 206 + STEP * i, y, 72, name.upper())
    put("semicolon", 908, y, 72, ";")
    put("apostrophe", 986, y, 72, "'")
    put("return", 1064, y, 208, "Return")

    y = 452
    put("lshift", 68, y, 142, "Shift")
    put("iso", 218, y, 72, "ISO `", optional=True)
    for i, name in enumerate("zxcvbnm"):
        put(name, 298 + STEP * i, y, 72, name.upper())
    put("comma", 844, y, 72, ",")
    put("period", 922, y, 72, ".")
    put("slash", 1000, y, 72, "/")
    put("rshift", 1078, y, 194, "Shift")

    y = 548
    for name, x, w, label in (
        ("lctrl", 68, 86, "Control"),
        ("lopt", 162, 86, "Option"),
        ("lcmd", 256, 86, "Command"),
        ("space", 350, 636, "Space"),
        ("rcmd", 994, 86, "Command"),
        ("ropt", 1088, 86, "Option"),
        ("rctrl", 1182, 90, "Control"),
    ):
        put(name, x, y, w, label)
    return keys


KEYS = build_positions()


def A(main, kind, sub="", shift=""):
    return Action(main, kind, sub, shift)


BASE = {
    "caps": A("Escape", "layer", "hold: Nav"),
    "tab": A("Tab", "layer", "hold: Homerow"),
    "space": A("Space", "layer", "hold: Num + Sym"),
    "a": A("Control", "modifier", "tap: A"),
    "s": A("Option", "modifier", "tap: S"),
    "d": A("Command", "modifier", "tap: D"),
    "f": A("Shift", "modifier", "tap: F"),
    "j": A("Shift", "modifier", "tap: J"),
    "k": A("Command", "modifier", "tap: K"),
    "l": A("Option", "modifier", "tap: L"),
    "semicolon": A("Control", "modifier", "tap: ; / Opt: ö"),
    "lcmd": A("Shift", "modifier", "left Cmd"),
    "rcmd": A("Command", "modifier", "right Cmd"),
}

NAV = {
    "caps": A("NAV", "layer", "hold Caps"),
    "lcmd": A("Shift", "modifier", "left Cmd"),
    "rcmd": A("Command", "modifier", "right Cmd"),
    "a": A("Control", "modifier"),
    "s": A("Option", "modifier"),
    "d": A("Command", "modifier"),
    "f": A("Shift", "modifier"),
    "h": A("←", "nav", "left"),
    "j": A("↓", "nav", "down"),
    "k": A("↑", "nav", "up"),
    "l": A("→", "nav", "right"),
    "w": A("Word →", "nav"),
    "u": A("Page ↑", "nav"),
    "o": A("Page ↓", "nav"),
    "t": A("Doc ↑", "nav"),
    "g": A("Doc ↓", "nav"),
    "0": A("Line ←", "nav"),
    "4": A("Line →", "nav"),
    "lbrack": A("Escape", "edit"),
    "x": A("Ctrl+D", "edit", "forward delete"),
    "comma": A("Del →", "edit"),
    "v": A("Del →", "edit"),
    "semicolon": A("Del →", "edit", "modifier aware"),
    "b": A("Backsp", "edit"),
    "m": A("Backsp", "edit", "modifier aware"),
    "n": A("Return", "edit"),
    "space": A("Return", "edit", "modifier aware"),
}

NUMSYM = {
    "space": A("NUM + SYM", "layer", "hold 220 ms"),
    "caps": A("Escape", "layer", "hold: Nav"),
    "lcmd": A("Shift", "modifier", "left Cmd"),
    "rcmd": A("Command", "modifier", "right Cmd"),
    "q": A("[", "symbol", shift="{"),
    "w": A("7", "number", shift="&"),
    "e": A("8", "number", shift="*"),
    "r": A("9", "number", shift="("),
    "t": A("]", "symbol", shift="}"),
    "a": A(";", "symbol", shift=":"),
    "s": A("4", "number", shift="$"),
    "d": A("5", "number", shift="%"),
    "f": A("6", "number", shift="^"),
    "g": A("=", "symbol", shift="+"),
    "z": A("`", "symbol", shift="~"),
    "x": A("1", "number", shift="!"),
    "c": A("2", "number", shift="@"),
    "v": A("3", "number", shift="#"),
    "b": A("0", "number", shift=")"),
    "tab": A(".", "symbol", shift=">"),
    "grave": A("-", "symbol", shift="_"),
    "iso": A("-", "symbol", "MacBook only", shift="_"),
    "1": A("\\", "symbol", shift="|"),
    "j": A("Shift", "modifier", "tap: J"),
    "k": A("Command", "modifier", "tap: K"),
    "l": A("Option", "modifier", "tap: L"),
    "semicolon": A("Control", "modifier", "tap: ;"),
}

SWEDISH = {
    "lbrack": A("å", "swedish", "Swedish vowel", shift="Å"),
    "semicolon": A("ö", "swedish", "Swedish vowel", shift="Ö"),
    "apostrophe": A("ä", "swedish", "Swedish vowel", shift="Ä"),
    "rbrack": A("¨", "swedish", "dead key", shift="^"),
    "bslash": A("'", "swedish", shift="*"),
    "equal": A("´", "swedish", "dead key", shift="`"),
    "s": A("Option", "modifier", "hold S"),
    "l": A("Option", "modifier", "hold L"),
    "lopt": A("Option", "modifier", "physical"),
    "ropt": A("Option", "modifier", "physical"),
    "lcmd": A("Shift", "modifier", "left Cmd"),
    "rcmd": A("Command", "modifier", "right Cmd"),
}

PRACTICE = {
    "caps": A("Escape", "layer", "hold: Nav"),
    "tab": A("Tab", "layer", "hold: Homerow"),
    "space": A("Space", "layer", "hold: Num + Sym"),
    "a": A("Control", "modifier", "tap: A"),
    "s": A("Option", "modifier", "tap: S"),
    "d": A("Command", "modifier", "tap: D"),
    "f": A("Shift", "modifier", "tap: F"),
    "j": A("Shift", "modifier", "tap: J"),
    "k": A("Command", "modifier", "tap: K"),
    "l": A("Option", "modifier", "tap: L"),
    "semicolon": A("Control", "modifier", "tap: ; / Opt: ö"),
    "lopt": A("Shift", "modifier", "physical Left Alt"),
}
for key in ("1", "2", "3", "4", "5", "6", "7", "8", "9", "0",
            "backspace", "return", "lshift", "rshift", "lctrl",
            "lcmd", "rcmd", "ropt", "rctrl"):
    PRACTICE[key] = A("OFF", "off", "physical key")


LAYERS = [
    ("01-base", "Base", "Tap letters normally · hold home keys for CAGS / SGAC", BASE,
     "Opposite-hand chords resolve on key release; hold 200 ms first for same-hand shortcuts.",
     "Sculpt: left Alt → Shift, right Alt → Command, Windows → Option. MacBook F1–F12 = media."),
    ("02-caps-extend", "Caps · Extend", "Hold Caps for Vim-style H/J/K/L arrows, editing, and CAGS", NAV,
     "Caps+S+H/L = word motion   ·   Caps+F+H/L = select   ·   Caps+D+H/L = line edges",
     "Physical left Cmd (Sculpt left Alt) is Shift; physical right Cmd (Sculpt right Alt) is Command."),
    ("03-space-num-sym", "Space · numbers + symbols", "Hold Space with the right thumb · left-hand Miryoku-style number block", NUMSYM,
     "Top-right character on a key is its Shift output. Hold J while Space is held for symbols.",
     "The dotted ISO key near Z and the § / ` key left of 1 both give minus on the MacBook."),
    ("04-option-swedish", "Option · Swedish", "Hold either Option, or hold S / L on the home row", SWEDISH,
     "Keep the macOS input source on U.S.   ·   ¨  ^  ´  ` are dead keys   ·   both Options + ] = dead tilde",
     "On the Sculpt, physical Windows keys produce Option; left Alt is Shift and right Alt is Command."),
    ("05-violento", "Violento · practice", "Toggle with physical Control + Alt + Command/Windows + V", PRACTICE,
     "Left Alt/Option sends Shift on both keyboards. Other physical mods, digits, arrows and editing keys are silent.",
     "Physical Escape, Delete, arrows, Home/End and Page Up/Down are also off; layer replacements still work."),
]


def txt(x, y, value, size=16, color="#243047", weight="normal", anchor="start", extra=""):
    return (f'<text x="{x}" y="{y}" font-family="Arial Unicode MS, Arial" '
            f'font-size="{size}" font-weight="{weight}" fill="{color}" '
            f'text-anchor="{anchor}" {extra}>{escape(value)}</text>')


def pill(x, y, label, fill, stroke, color, width=None):
    width = width or max(84, 20 + len(label) * 8)
    return (f'<rect x="{x}" y="{y}" width="{width}" height="29" rx="14" '
            f'fill="{fill}" stroke="{stroke}" stroke-width="1"/>'
            + txt(x + width / 2, y + 20, label, 12, color, "bold", "middle"))


def key_svg(name, action):
    pos = KEYS[name]
    kind = action.kind if action else "plain"
    fill, border, ink = COLORS[kind]
    x, y, w = pos.x, pos.y, pos.w
    out = [f'<rect x="{x}" y="{y+4}" width="{w}" height="{KEY_H}" rx="11" fill="#AEB9C2" opacity=".28"/>']
    dash = ' stroke-dasharray="4 3"' if pos.optional else ""
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{KEY_H}" rx="11" fill="{fill}" '
               f'stroke="{border}" stroke-width="1.5"{dash}/>')
    if not action:
        label = pos.label
        size = 22 if len(label) == 1 and not label.isalnum() else 16 if len(label) < 9 else 12
        if w <= 95 and len(label) >= 7:
            size = 13
        out.append(txt(x + w / 2, y + 42, label, size, "#67758A", "normal", "middle"))
        return "".join(out)

    out.append(txt(x + 10, y + 16, pos.label, 10, ink))
    if action.shift:
        out.append(txt(x + w - 9, y + 19, action.shift, 15, "#6555A2", "bold", "end"))
    main = action.main
    size = 24 if len(main) <= 2 else 17 if len(main) <= 7 else 14
    if w < 100 and len(main) >= 7:
        size = 13 if len(main) < 9 else 10
    baseline = y + (44 if not action.sub else 39)
    out.append(txt(x + w / 2, baseline, main, size, ink, "bold", "middle"))
    if action.sub:
        subsize = 10 if len(action.sub) <= 14 or w > 100 else 8
        out.append(txt(x + w / 2, y + 57, action.sub, subsize, ink, "normal", "middle"))
    return "".join(out)


def render(name, title, subtitle, overlay, note, footer):
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" '
             f'viewBox="0 0 {WIDTH} {HEIGHT}">',
             f'<title>{escape(title)} keyboard layer</title>',
             f'<desc>{escape(subtitle)}. {escape(note)}</desc>',
             '<rect width="1360" height="810" fill="#F5F3EF"/>',
             '<rect x="0" y="0" width="1360" height="11" fill="#354D76"/>',
             txt(68, 60, "KANATA / KEYMAP AT A GLANCE", 13, "#596A81", "bold"),
             txt(68, 109, title, 40, "#1F3048", "bold"),
             txt(69, 143, subtitle, 17, "#607086"),
             '<rect x="42" y="189" width="1256" height="462" rx="24" fill="#FFFFFF" stroke="#E1E6E8" stroke-width="2"/>']
    for key_name in KEYS:
        parts.append(key_svg(key_name, overlay.get(key_name)))
    parts.append(txt(68, 689, note, 15, "#3D4E64"))
    parts.append(pill(68, 718, "Modifier", *COLORS["modifier"]))
    parts.append(pill(184, 718, "Navigation", *COLORS["nav"]))
    parts.append(pill(322, 718, "Editing", *COLORS["edit"]))
    parts.append(pill(430, 718, "Layer key", *COLORS["layer"]))
    parts.append(pill(557, 718, "Number", *COLORS["number"]))
    parts.append(pill(668, 718, "Symbol", *COLORS["symbol"], width=96))
    parts.append(pill(772, 718, "Swedish", *COLORS["swedish"], width=110))
    parts.append(pill(890, 718, "Disabled", *COLORS["off"], width=110))
    parts.append(txt(68, 784, footer, 12, "#718093"))
    parts.append(txt(1272, 784, "CURRENT", 12, "#718093", anchor="end"))
    parts.append("</svg>")
    path = OUT / f"{name}.svg"
    path.write_text("\n".join(parts), encoding="utf-8")
    return path


if __name__ == "__main__":
    for layer in LAYERS:
        print(render(*layer))
