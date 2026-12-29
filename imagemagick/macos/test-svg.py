#!/usr/bin/env python3
"""test-svg.py <package folder>: can this ImageMagick package really draw an SVG, and does it keep other files out?"""
import os, pathlib, subprocess, sys, tempfile

root = pathlib.Path(sys.argv[1]).resolve()
coders = next(root.glob("lib/ImageMagick-*/modules-Q16HDRI/coders"))
env = {**os.environ, "DYLD_LIBRARY_PATH": str(root / "lib"), "MAGICK_HOME": str(root),
       "MAGICK_CONFIGURE_PATH": str(root / "etc/ImageMagick-7"), "MAGICK_CODER_MODULE_PATH": str(coders)}


def magick(*args):
    return subprocess.run([str(root / "bin/magick"), *map(str, args)], env=env, capture_output=True)


with tempfile.TemporaryDirectory() as tmp:
    tmp = pathlib.Path(tmp).resolve()
    magick("-size", "10x10", "xc:#ff0000", tmp / "red.png")
    (tmp / "a.svg").write_text(f"""<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="100" height="100">
<defs><linearGradient id="g"><stop offset="0" stop-color="#0000ff"/><stop offset="1" stop-color="#00ffff"/></linearGradient></defs>
<rect width="100" height="20" fill="url(#g)"/>
<path d="M0 30H100" stroke="#00ff00" stroke-width="10"/>
<text x="0" y="75" font-family="Arial" font-size="30" fill="#000">Text</text>
<image xlink:href="{tmp}/red.png" y="80" width="100" height="20"/>
</svg>""")
    run = magick(tmp / "a.svg", "-background", "white", "-flatten", "-depth", "8", "rgb:-")
    data = run.stdout
    if len(data) != 30000:
        sys.exit("FAILED: no drawing. " + run.stderr.decode(errors="replace"))
    at = lambda x, y: tuple(data[(y * 100 + x) * 3:][:3])
    checks = {
        "gradient": at(5, 10)[2] > 200 and at(5, 10)[1] < 60 and at(95, 10)[1] > 200,
        "outline": at(50, 30) == (0, 255, 0),
        "text": sum(max(at(x, y)) < 100 for x in range(70) for y in range(45, 80)) > 100,
        "linked file kept out": not any(at(x, y)[0] > 200 and at(x, y)[1] < 60 for x in range(100) for y in range(80, 100)),
    }
for name, ok in checks.items():
    print("ok    " if ok else "FAILED", name)
sys.exit(not all(checks.values()))
