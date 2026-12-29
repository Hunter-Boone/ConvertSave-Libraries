"""notices.py <build dir> <output>: licences of everything inside svg.so, read from the sources it was built from."""
import json, pathlib, sys

build, output = pathlib.Path(sys.argv[1]), sys.argv[2]
subprojects = build / "deps/subprojects"
parts = [
    ("librsvg", "LGPL-2.1-or-later", build / "librsvg", ["COPYING.LIB"]),
    *((name, licence, next(subprojects.glob(name + "-[0-9]*")), files) for name, licence, files in [
        ("glib", "LGPL-2.1-or-later", ["LICENSES/LGPL-2.1-or-later.txt"]),
        ("pango", "LGPL-2.0-or-later", ["COPYING"]),
        ("cairo", "LGPL-2.1-only OR MPL-1.1", ["COPYING", "COPYING-LGPL-2.1"]),
        ("fribidi", "LGPL-2.1-or-later", ["COPYING"]),
        ("proxy-libintl", "LGPL-2.0-or-later", ["COPYING"]),
        ("harfbuzz", "MIT-Modern-Variant", ["COPYING"]),
        ("pixman", "MIT", ["COPYING"]),
        ("libffi", "MIT", ["LICENSE"]),
        ("pcre2", "BSD-3-Clause", ["LICENCE.md"]),
        ("libpng", "libpng-2.0", ["LICENSE"]),
    ]),
]
version = lambda d: d.name.rsplit("-", 1)[-1] if d.name != "librsvg" else "2.62.4"
text = ["""SVG support in this ImageMagick package

ConvertSave rebuilt one file of the package, the SVG module (svg.so), so that
it can read SVG files. It contains the libraries listed here. The scripts that
built it, with the address and SHA-256 of every source, are in
https://github.com/Hunter-Boone/ConvertSave-Libraries (imagemagick/macos).
With them you can change any of these libraries and build the module again.

Libraries:
"""]
text += [f"  {name} {version(d)} ({licence})\n" for name, licence, d, _ in parts]
meta = json.loads((build / "crates.json").read_text())
# Only what is linked in: no tests, build scripts or macros
nodes = {n["id"]: n for n in meta["resolve"]["nodes"]}
macros = {p["id"] for p in meta["packages"] if any("proc-macro" in t["kind"] for t in p["targets"])}
used, todo = set(), [p["id"] for p in meta["packages"] if p["name"] == "librsvg-c"]
while todo:
    one = todo.pop()
    if one not in used and one not in macros:
        used.add(one)
        todo += [d["pkg"] for d in nodes[one]["deps"] if any(k["kind"] is None for k in d["dep_kinds"])]
text.append("\nRust crates inside librsvg:\n")
text += sorted({f"  {p['name']} {p['version']} ({p['license'] or 'see its source'}) {p['repository'] or ''}\n"
                for p in meta["packages"] if p["id"] in used and p["source"]})
seen = {}
for name, _, folder, files in parts:
    for file in files:
        content = (folder / file).read_text(encoding="utf-8", errors="replace")
        if content in seen:
            text.append(f"\n{'=' * 70}\n{name}: {file} (same text as {seen[content]})\n")
            continue
        seen[content] = name
        text.append(f"\n{'=' * 70}\n{name}: {file}\n{'=' * 70}\n{content}")
# The crates' own licence texts, each once
packages = [p for p in meta["packages"] if p["id"] in used and p["source"]]
for p in sorted(packages, key=lambda p: p["name"]):
    for file in sorted(pathlib.Path(p["manifest_path"]).parent.glob("LICEN[SC]E*")):
        content = file.read_text(encoding="utf-8", errors="replace") if file.is_file() else ""
        if content and content not in seen:
            seen[content] = p["name"]
            text.append(f"\n{'=' * 70}\n{p['name']}: {file.name}\n{'=' * 70}\n{content}")
pathlib.Path(output).write_text("".join(text), encoding="utf-8")
