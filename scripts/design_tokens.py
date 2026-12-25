"""Design tokens: design/tokens/tokens.json is the one place a colour, size or radius is edited; this writes every copy.

  python3 scripts/design_tokens.py                                   # rewrite the copies in this repo
  python3 scripts/design_tokens.py --check                           # fail when a copy is out of date (tests/test_design_tokens.py)
  python3 scripts/design_tokens.py ../videowall/server/page.html     # another page: only its token block

A page takes the tokens between two comments: `/* tokens: light dark */` (or `/* tokens: light */` for a screen that is
always light, like the TV) and `/* tokens end */`. After changing a seed, run apps/office/tool/palette.dart first.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS = ROOT / "design/tokens/tokens.json"
DART = ROOT / "apps/office/lib/tokens.g.dart"
PAGES = [ROOT / "apps/site/web/style.css", ROOT / "apps/tv/index.html"]
BLOCK = re.compile(r"(?P<pad>[ \t]*)/\* tokens: (?P<modes>light(?: dark)?) \*/.*?/\* tokens end \*/", re.S)


def cap(s):
    return s[0].upper() + s[1:]


def kebab(s):
    return re.sub(r"(?<=[a-z0-9])([A-Z])", r"-\1", s).lower()


def extra(t):
    """The palette roles that are ours (brand, lesson, booking, ...), not Material's."""
    names = [s for s in t["seeds"] if s != "paper"]
    return [r for n in names for r in (n, f"on{cap(n)}", f"{n}Container", f"on{cap(n)}Container")]


def css_vars(t, mode):
    own = set(extra(t))
    return [f"--md-{'extended' if k in own else 'sys'}-color-{kebab(k)}: {v[mode].lower()};" for k, v in t["palette"].items()]


def css_block(t, modes, pad=""):
    fixed = [f"--space-{k[1:]}: {v}px;" for k, v in t["spacing"].items()]
    fixed += [f"--md-sys-shape-corner-{kebab(k)}: {v}px;" for k, v in t["radius"].items()]
    fixed.append("--md-sys-shape-corner-full: 999px;")
    # rem, so that the TV and other big screens keep scaling with the root size
    fixed += [f"--md-sys-typescale-{kebab(k)}-size: {v['size'] / 16:g}rem;" for k, v in t["type"].items()]

    def lines(items, indent):
        return "\n".join(f"{pad}{indent}{' '.join(items[i:i + 4])}" for i in range(0, len(items), 4))
    out = [f"{pad}/* tokens: {modes} */", f"{pad}/* written by scripts/design_tokens.py from openlabtwin design/tokens/tokens.json: do not edit here */",
           f"{pad}:root {{ color-scheme: {modes};", lines(fixed, "  "), lines(css_vars(t, "light"), "  "), f"{pad}}}"]
    if "dark" in modes:
        out += [f"{pad}@media (prefers-color-scheme: dark) {{ :root {{", lines(css_vars(t, "dark"), "  "), f"{pad}}} }}"]
    return "\n".join([*out, f"{pad}/* tokens end */"])


def page(text, t):
    new, n = BLOCK.subn(lambda m: css_block(t, m["modes"], m["pad"]), text)
    if n != 1:
        raise ValueError(f"needs exactly one token block, found {n}")
    return new


def dart(t):
    own = extra(t)

    def col(k, mode):
        return f"Color(0xFF{t['palette'][k][mode][1:].upper()})"
    out = ["// Written by scripts/design_tokens.py from design/tokens/tokens.json: do not edit here.",
           "import 'package:material_ui/material_ui.dart';", ""]
    out += [f"const double kSpace{k[1:]} = {v};" for k, v in t["spacing"].items()]
    out += [f"const double kRadius{cap(k)} = {v};" for k, v in t["radius"].items()]
    out += [f"const double kElevation{k[-1]} = {v};" for k, v in t["elevation"].items()]
    out += [f"const double kIcon{'' if k == 'base' else cap(k)} = {v};" for k, v in t["icon"].items()]
    out += [f"const double k{cap(k)} = {v};" for k, v in t["size"].items()]
    for mode in ("light", "dark"):
        out += ["", f"const {mode}Scheme = ColorScheme(", f"  brightness: Brightness.{mode},"]
        out += [f"  {k}: {col(k, mode)}," for k in t["palette"] if k not in own]
        out.append(");")
    out += ["", "/// Colours with a meaning of their own, beside Material's roles: our red (brand), what a card is (lesson, booking, event) and how",
            "/// something is doing (success, warning; an error is `ColorScheme.error`).", "class LabColors {", "  const LabColors._({"]
    out += [f"    required this.{k}," for k in own] + ["  });", "", f"  final Color {', '.join(own)};", ""]
    for mode in ("light", "dark"):
        out += [f"  static const {mode} = LabColors._("] + [f"    {k}: {col(k, mode)}," for k in own] + ["  );", ""]
    out += ["  static LabColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;", "}",
            "", "const labTextTheme = TextTheme("]
    out += [f"  {k}: TextStyle(fontSize: {v['size']}, fontWeight: FontWeight.w{v['weight']}, height: {v['height']}, letterSpacing: {v['letterSpacing']}),"
            for k, v in t["type"].items()]
    return "\n".join([*out, ");", ""])


def outputs(extra_pages=()):
    """[(path, text it should have)] for every copy."""
    t = json.loads(TOKENS.read_text())
    if extra_pages:
        return [(p, page(p.read_text(), t)) for p in extra_pages]
    return [(DART, dart(t))] + [(p, page(p.read_text(), t)) for p in PAGES]


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--check"]
    old = [(p, text) for p, text in outputs([Path(a).resolve() for a in args]) if not p.exists() or p.read_text() != text]
    for p, text in old:
        if "--check" in sys.argv:
            print(f"out of date: {p} (run scripts/design_tokens.py)")
        else:
            p.write_text(text)
            print(f"wrote {p}")
    sys.exit(1 if old and "--check" in sys.argv else 0)
