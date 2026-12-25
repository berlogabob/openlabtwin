"""The copies of the design tokens are current, their colours are readable, and the pages use them. Run: uv run python tests/test_design_tokens.py"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import design_tokens as D  # noqa: E402

tokens = json.loads(D.TOKENS.read_text())
palette = tokens["palette"]

for path, text in D.outputs():
    assert path.read_text() == text, f"{path} is out of date: run python3 scripts/design_tokens.py"


def light(hexa):
    parts = [int(hexa[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    parts = [p / 12.92 if p <= .04045 else ((p + .055) / 1.055) ** 2.4 for p in parts]
    return .2126 * parts[0] + .7152 * parts[1] + .0722 * parts[2]


def contrast(a, b):
    hi, lo = sorted((light(a), light(b)), reverse=True)
    return (hi + .05) / (lo + .05)


# text on its own colour, and coloured text on the page and on a card (WCAG AA: 4.5)
pairs = [(f"on{D.cap(k)}", k) for k in palette if f"on{D.cap(k)}" in palette]
named = ["onSurface", "onSurfaceVariant", "primary", "error", *(s for s in tokens["seeds"] if s in palette)]
pairs += [(k, page) for k in named for page in ("surface", "surfaceContainerLow")]
for text, back in pairs:
    for mode in ("light", "dark"):
        c = contrast(palette[text][mode], palette[back][mode])
        assert c >= 4.5, f"{text} on {back}, {mode}: {c:.1f}"

# no colour by hand outside the token block; black and white are for pictures, the TV's others are the Semana 8 poster
for page in D.PAGES:
    text = D.BLOCK.sub("", page.read_text()).split("</style>")[0]
    for line in text.splitlines():
        if "week" in line or ".tag" in line or ".mark" in line or ".chip" in line and "--cat" in line:
            continue
        found = set(re.findall(r"#[0-9a-fA-F]{3,8}\b(?=[;\s,)])", line)) - {"#fff", "#000"}
        assert not found, f"{page.name}: {found} in: {line.strip()}"
    used = set(re.findall(r"var\((--(?:md|space)-[a-z0-9-]+)", text))
    known = set(re.findall(r"(--(?:md|space)-[a-z0-9-]+):", page.read_text()))
    assert used <= known, f"{page.name}: unknown tokens {used - known}"
print("ok")
