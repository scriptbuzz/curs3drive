# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
"""Build the architecture diagrams from their source files and check their layout.

For every <folder>/docs/diagrams/src/<name>.svg, in the shared docs folder and in
each option folder, the script:
1. Embeds each icon referenced as href="icons/<file>.svg", taken from the one
   shared folder docs/diagrams/icons, as a data URI, so the finished diagram is a single file that renders on GitHub and in any browser.
2. Writes the result to <folder>/docs/diagrams/<name>.svg.
3. With --png FOLDER, renders <name>.png into that folder at twice the size, for
   slides or a visual check. The PNG files are not kept in the repository.
4. Measures every text element in Chrome and fails if any text runs off the
   canvas, leaves the box named in its data-in attribute, or overlaps other text,
   an icon or a numbered step marker.

Usage (macOS, Windows or Linux, with Google Chrome installed):
    python tools/build_diagrams.py
    python tools/build_diagrams.py --png ~/Desktop
    python tools/build_diagrams.py --chrome "C:/Program Files/Google/Chrome/Application/chrome.exe"
"""

from __future__ import annotations

import argparse
import base64
import html
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# The diagram folders: the shared production design and one folder for each option.
DIAGRAM_FOLDERS = [ROOT / "docs" / "diagrams",
                   ROOT / "option-1-vpn" / "docs" / "diagrams",
                   ROOT / "option-2-no-vpn" / "docs" / "diagrams"]
# The AWS icons, shared by every diagram.
ICONS = ROOT / "docs" / "diagrams" / "icons"
ICON_HREF = re.compile(r'href="icons/([A-Za-z0-9._-]+\.svg)"')
VIEWBOX = re.compile(r'viewBox="0 0 (\d+) (\d+)"')
PADDING = 4  # minimum distance in pixels between text and the edge of its box

CHROME_CANDIDATES = [
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    "google-chrome",
    "google-chrome-stable",
    "chromium",
    "chromium-browser",
]

MEASURE_SCRIPT = """
<script>
const svg = document.querySelector('svg');
const base = svg.getBoundingClientRect();
const box = el => { const r = el.getBoundingClientRect();
  return {x: r.left - base.left, y: r.top - base.top, w: r.width, h: r.height}; };
const overlap = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
const W = svg.viewBox.baseVal.width, H = svg.viewBox.baseVal.height, P = %(padding)d;
const problems = [];
const texts = [...svg.querySelectorAll('text')].map(el => ({el, b: box(el), t: el.textContent.trim()}));
const obstacles = [...svg.querySelectorAll('image, .marker')].map(el => ({b: box(el), t: el.getAttribute('href')?.slice(0, 30) || el.textContent.trim() || 'marker'}));
for (const {el, b, t} of texts) {
  if (b.x < 0 || b.y < 0 || b.x + b.w > W || b.y + b.h > H) problems.push(`Text runs off the canvas: "${t}"`);
  const inId = el.closest('[data-in]')?.getAttribute('data-in');
  if (inId) {
    const container = svg.getElementById(inId);
    if (!container) problems.push(`Text "${t}" names a missing box "${inId}"`);
    else { const c = box(container);
      if (b.x < c.x + P || b.y < c.y + P || b.x + b.w > c.x + c.w - P || b.y + b.h > c.y + c.h - P)
        problems.push(`Text leaves its box "${inId}": "${t}"`); }
  }
  if (el.closest('.marker')) continue;
  for (const o of obstacles) if (overlap(b, o.b)) problems.push(`Text "${t}" overlaps an icon or marker (${o.t})`);
}
for (let i = 0; i < texts.length; i++) for (let j = i + 1; j < texts.length; j++) {
  const a = texts[i], c = texts[j];
  if (a.el.closest('.marker') && a.el.closest('.marker') === c.el.closest('.marker')) continue;
  if (overlap(a.b, c.b)) problems.push(`Text "${a.t}" overlaps text "${c.t}"`);
}
const out = document.createElement('pre'); out.id = 'result';
out.textContent = JSON.stringify({texts: texts.length, icons: obstacles.length, problems});
document.body.appendChild(out);
</script>
"""


def find_chrome(explicit: str | None) -> str:
    for candidate in ([explicit] if explicit else []) + CHROME_CANDIDATES:
        if candidate and (Path(candidate).exists() or shutil.which(candidate)):
            return candidate
    sys.exit("Google Chrome was not found. Pass its path with --chrome.")


def embed_icons(svg: str, icons: Path) -> str:
    def to_data_uri(match: re.Match) -> str:
        icon = (icons / match.group(1)).read_bytes()
        return 'href="data:image/svg+xml;base64,' + base64.b64encode(icon).decode("ascii") + '"'

    return ICON_HREF.sub(to_data_uri, svg)


def chrome(binary: str, *args: str) -> str:
    with tempfile.TemporaryDirectory() as profile:
        result = subprocess.run(
            [binary, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
             f"--user-data-dir={profile}", *args],
            capture_output=True, text=True, timeout=120,
        )
    return result.stdout


def build(name: Path, binary: str, png_folder: Path | None) -> list[str]:
    source = name.read_text(encoding="utf-8")
    width, height = map(int, VIEWBOX.search(source).groups())
    finished = embed_icons(source, ICONS)
    svg_path = name.parent.parent / name.name
    svg_path.write_text(finished, encoding="utf-8")

    if png_folder:
        png_path = png_folder / svg_path.with_suffix(".png").name
        chrome(binary, "--force-device-scale-factor=2", f"--window-size={width},{height}",
               f"--screenshot={png_path}", svg_path.as_uri())

    with tempfile.TemporaryDirectory() as folder:
        page = Path(folder) / "measure.html"
        page.write_text(
            "<!doctype html><html><head><meta charset='utf-8'><style>body{margin:0}</style></head><body>"
            + re.sub(r"^<\?xml[^>]*>\s*", "", finished)
            + MEASURE_SCRIPT % {"padding": PADDING}
            + "</body></html>",
            encoding="utf-8",
        )
        dom = chrome(binary, f"--window-size={width},{height}", "--virtual-time-budget=3000",
                     "--dump-dom", page.as_uri())

    found = re.search(r'<pre id="result">(.*?)</pre>', dom, re.S)
    if not found:
        return [f"{name.name}: Chrome returned no measurements."]
    report = json.loads(html.unescape(found.group(1)))
    print(f"{svg_path.relative_to(ROOT)}: {report['texts']} text elements, {report['icons']} icons and markers checked, "
          f"{len(report['problems'])} problems.")
    return [f"{name.name}: {p}" for p in report["problems"]]


def main() -> int:
    parser = argparse.ArgumentParser(description="Build the diagrams and check their layout.")
    parser.add_argument("--chrome", help="path to the Google Chrome program")
    parser.add_argument("--png", type=Path, help="folder to write PNG copies of the diagrams into")
    args = parser.parse_args()
    binary = find_chrome(args.chrome or os.environ.get("CHROME"))

    problems: list[str] = []
    for folder in DIAGRAM_FOLDERS:
        for source in sorted((folder / "src").glob("*.svg")):
            problems += build(source, binary, args.png.expanduser().resolve() if args.png else None)

    for problem in problems:
        print("  " + problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
