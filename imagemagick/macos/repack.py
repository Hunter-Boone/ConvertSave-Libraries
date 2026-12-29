"""repack.py <package.tar.gz> <member> <new file> <notices> <output.tar.gz>

Copies the package with one file exchanged and the notices added. Everything
else is taken over as it is: content, order, modes, times and links.
"""
import gzip, io, sys, tarfile

package, member, new, notices, output = sys.argv[1:]
swapped = 0
with tarfile.open(package, "r:gz") as old, open(output, "wb") as raw, \
        gzip.GzipFile("", "wb", 9, raw, mtime=0) as packed, tarfile.open(fileobj=packed, mode="w", format=old.format) as tar:
    prefix = ""
    for info in old:
        data = old.extractfile(info).read() if info.isreg() else None
        if info.name in (member, "./" + member):
            prefix = info.name[:-len(member)]
            data = open(new, "rb").read()
            info.size, swapped = len(data), swapped + 1
        tar.addfile(info, io.BytesIO(data) if data is not None else None)
    text = open(notices, "rb").read()
    info = tarfile.TarInfo(prefix + "share/doc/ImageMagick-7/SVG-NOTICES.txt")
    info.size, info.mode = len(text), 0o644
    tar.addfile(info, io.BytesIO(text))
if swapped != 1:
    sys.exit(f"{member} is {swapped} times in {package}")
