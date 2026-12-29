# SVG support for the Mac ImageMagick packages

`imagemagick-macos-arm64.tar.gz` and `imagemagick-macos-x86_64.tar.gz` come
from `build-imagemagick-libraw.yml`. Its recipe has no libxml2 and no librsvg,
so ImageMagick is built without an SVG reader and every SVG conversion fails.

`build-svg-module.sh` builds the SVG module (`svg.so`) again, from the same
ImageMagick source and settings, with [librsvg](https://gitlab.gnome.org/GNOME/librsvg)
inside. It changes that one file and adds the licences. The rest of the package
stays byte for byte the same.

Why librsvg and not only libxml2: libxml2 switches on ImageMagick's own SVG
renderer, which reports success but leaves out outlines and draws gradients
black. The Windows package uses librsvg too.

## Build

On an Apple Silicon Mac with Xcode and Rust (`rustup target add x86_64-apple-darwin`).
Nothing is installed; everything goes into the work folder (about 3 GB).

```sh
curl -LO https://download.imagemagick.org/archive/releases/ImageMagick-7.1.2-8.tar.xz
# sha256 a4bc9a9b1cdc1fac9ba78b29027378334a6a9221b101560ea97b967c9520f9af
for arch in arm64 x86_64; do
  ./build-svg-module.sh $arch old/imagemagick-macos-$arch.tar.gz ImageMagick-7.1.2-8.tar.xz work new/imagemagick-macos-$arch.tar.gz
done
```

The ImageMagick source must be the version the package has. Give the script the
original package (November 2025), not one it has already changed.

The script stops when the module links to anything that is not in macOS or the
package, uses functions macOS 11 does not have, or has paths of the build
machine in it.

## Test

`test-svg.py <package folder>` draws a small SVG and checks the pixels. Run it on every
package before publishing: a list of formats is not enough, because it shows
SVG as readable even in a build that cannot read it.
