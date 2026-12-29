#!/bin/bash
# build-svg-module.sh <arm64|x86_64> <package.tar.gz> <ImageMagick source.tar.xz> <work dir> <output.tar.gz>
#
# Gives a macOS ImageMagick package a working SVG reader. The packages were
# built without libxml2 and librsvg, so their svg.so could not read any SVG.
# This builds svg.so again, from the same ImageMagick source and configuration,
# with librsvg inside it. Every other file of the package stays as it is.
#
# Runs on an Apple Silicon Mac with Xcode and Rust, for both architectures.
# Everything else is downloaded into the work dir, pinned by hash.
set -euo pipefail
ARCH=$1; PACKAGE=$(realpath "$2"); SOURCE=$(realpath "$3"); mkdir -p "$4"; WORK=$(realpath "$4"); OUT=$5
HERE=$(cd "$(dirname "$0")" && pwd)
RSVG=2.62.4
RSVG_SHA=c982b8157a054b803493bf994d31e50105eb948dd8da6b4ab9734e8d392712a3
case $ARCH in
  arm64) CPU=aarch64; TARGET=aarch64-apple-darwin;;
  x86_64) CPU=x86_64; TARGET=x86_64-apple-darwin;;
  *) echo "unknown architecture: $ARCH" >&2; exit 2;;
esac
export MACOSX_DEPLOYMENT_TARGET=11.0
SDK=$(xcrun --show-sdk-path)
B=$WORK/$ARCH; P=$B/prefix; mkdir -p "$B"
# No Homebrew: nothing from this machine may end up in the package
export PATH="$WORK/venv/bin:$HOME/.cargo/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export CARGO_HOME=$WORK/cargo
export MESON_PACKAGE_CACHE_DIR=$WORK/sources; mkdir -p "$WORK/sources"
unset CFLAGS CXXFLAGS LDFLAGS CPATH LIBRARY_PATH

if [ ! -e "$WORK/venv/ok" ]; then
  /usr/bin/python3 -m venv "$WORK/venv"
  "$WORK/venv/bin/pip" -q install meson==1.9.1 ninja==1.13.0 pkgconf==2.4.3.post2 packaging==25.0
  touch "$WORK/venv/ok"
fi
export PKG_CONFIG; PKG_CONFIG=$(command -v pkg-config || command -v pkgconf)

echo "== $ARCH: glib, cairo, pango and the rest"
if [ ! -e "$B/deps.ok" ]; then
  rm -rf "$B/deps" "$B/deps-build" "$B/root" "$P"; cp -R "$HERE/deps" "$B/deps"
  cat > "$B/cross.ini" <<X
[binaries]
c = ['clang', '-arch', '$ARCH', '-isysroot', '$SDK']
cpp = ['clang++', '-arch', '$ARCH', '-isysroot', '$SDK']
objc = ['clang', '-arch', '$ARCH', '-isysroot', '$SDK']
objcpp = ['clang++', '-arch', '$ARCH', '-isysroot', '$SDK']
ar = 'ar'
strip = 'strip'
pkg-config = '$PKG_CONFIG'
[built-in options]
c_args = ['-mmacosx-version-min=11.0', '-fvisibility=hidden']
cpp_args = ['-mmacosx-version-min=11.0', '-fvisibility=hidden']
objc_args = ['-mmacosx-version-min=11.0', '-fvisibility=hidden']
c_link_args = ['-mmacosx-version-min=11.0']
cpp_link_args = ['-mmacosx-version-min=11.0']
[properties]
needs_exe_wrapper = true
pkg_config_libdir = '$P/lib/pkgconfig'
[host_machine]
system = 'darwin'
subsystem = 'macos'
kernel = 'xnu'
cpu_family = '$CPU'
cpu = '$CPU'
endian = 'little'
X
  meson setup "$B/deps-build" "$B/deps" --cross-file "$B/cross.ini" --prefix "$P" --libdir lib \
    --sysconfdir /etc --localstatedir /var -Dglib:gio_module_dir=/var/empty/gio-modules > "$B/meson.log" 2>&1 || { tail -30 "$B/meson.log"; exit 1; }
  # Found in the new SDK, but older macOS does not have it: calling it would crash there
  sed -i '' 's|^#define HAVE_PIPE2 1$||' "$B"/deps-build/subprojects/glib-*/config.h
  # DESTDIR, because the module folder is outside the prefix; the link makes the .pc files right
  DESTDIR=$B/root ninja -C "$B/deps-build" install > "$B/ninja.log" 2>&1 || { grep -m1 -A25 FAILED "$B/ninja.log"; exit 1; }
  ln -s "$B/root$P" "$P"
  # In macOS itself, but without .pc files; librsvg asks for FreeType without using it here
  printf 'Name: libxml2\nDescription: x\nVersion: 2.9.4\nLibs: -lxml2\nCflags: -I%s/usr/include/libxml2\n' "$SDK" > "$P/lib/pkgconfig/libxml-2.0.pc"
  printf 'Name: freetype2\nDescription: x\nVersion: 26.0.0\nLibs:\nCflags:\n' > "$P/lib/pkgconfig/freetype2.pc"
  touch "$B/deps.ok"
fi

echo "== $ARCH: librsvg $RSVG"
if [ ! -e "$B/rsvg.ok" ]; then
  [ -e "$WORK/librsvg-$RSVG.tar.xz" ] || curl -sSfL -o "$WORK/librsvg-$RSVG.tar.xz" "https://download.gnome.org/sources/librsvg/${RSVG%.*}/librsvg-$RSVG.tar.xz"
  echo "$RSVG_SHA  $WORK/librsvg-$RSVG.tar.xz" | shasum -a 256 -c -
  rm -rf "$B/librsvg"; mkdir "$B/librsvg"; tar xJf "$WORK/librsvg-$RSVG.tar.xz" -C "$B/librsvg" --strip-components=1
  (cd "$B/librsvg" && PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_LIBDIR=$P/lib/pkgconfig PKG_CONFIG_ALL_STATIC=1 SYSTEM_DEPS_LINK=static \
    SYSTEM_DEPS_LIBXML2_LINK=dylib SYSTEM_DEPS_FREETYPE2_LINK=dylib \
    RUSTFLAGS="--remap-path-prefix=$WORK=." cargo rustc --release --locked -p librsvg-c --target "$TARGET" --target-dir "$B/target" --crate-type staticlib > "$B/cargo.log" 2>&1) || { tail -40 "$B/cargo.log"; exit 1; }
  (cd "$B/librsvg" && cargo metadata --locked --format-version 1 --manifest-path librsvg-c/Cargo.toml --filter-platform "$TARGET" > "$B/crates.json")
  I=$P/include/librsvg; mkdir -p "$I"; cp "$B"/librsvg/include/librsvg/*.h "$I/"
  IFS=. read -r maj min mic <<< "$RSVG"
  sed -e "s/@LIBRSVG_MAJOR_VERSION@/$maj/;s/@LIBRSVG_MINOR_VERSION@/$min/;s/@LIBRSVG_MICRO_VERSION@/$mic/;s/@PACKAGE_VERSION@/$RSVG/" "$B/librsvg/include/librsvg/rsvg-version.h.in" > "$I/rsvg-version.h"
  sed -e "s/@LIBRSVG_HAVE_PIXBUF@/0/" "$B/librsvg/include/librsvg/rsvg-features.h.in" > "$I/rsvg-features.h"
  touch "$B/rsvg.ok"
fi

echo "== $ARCH: svg.so"
rm -rf "$B/package" "$B/src"; mkdir "$B/package" "$B/src"
tar xzf "$PACKAGE" -C "$B/package"; tar xf "$SOURCE" -C "$B/src" --strip-components=1
CODERS=$(cd "$B/package" && ls -d lib/ImageMagick-*/modules-Q16HDRI/coders)
# The configuration the package was built with. Ghostscript's headers are not
# needed: svg.c does not use it.
cp "$B/package/include/ImageMagick-7/MagickCore/"{magick-baseconfig,version}.h "$B/src/MagickCore/"
sed -i '' 's|^#define MAGICKCORE_GS_DELEGATE 1$||' "$B/src/MagickCore/magick-baseconfig.h"
printf '_RegisterSVGImage\n_UnregisterSVGImage\n' > "$B/exports"
RSVG_LIB=$(ls "$B/target/$TARGET/release/"lib*rsvg*.a)
export PKG_CONFIG_LIBDIR=$P/lib/pkgconfig
clang -arch "$ARCH" -isysroot "$SDK" -mmacosx-version-min=11.0 -ffile-prefix-map="$B/src/"= -Os -fexceptions -fno-common -pthread -fPIC \
  -DHAVE_CONFIG_H -D_FORTIFY_SOURCE=0 -DMAGICKCORE_HDRI_ENABLE=1 -DMAGICKCORE_CHANNEL_MASK_DEPTH=32 -DMAGICKCORE_QUANTUM_DEPTH=16 \
  -DMAGICKCORE_XML_DELEGATE=1 -DMAGICKCORE_RSVG_DELEGATE=1 -DMAGICKCORE_CAIRO_DELEGATE=1 -DMAGICKCORE_PANGOCAIRO_DELEGATE=1 \
  -Wno-deprecated-declarations -I"$B/src" -I"$P/include" -I"$SDK/usr/include/libxml2" $("$PKG_CONFIG" --cflags gio-2.0 cairo pangocairo) \
  -bundle -o "$B/svg.so" "$B/src/coders/svg.c" "$B/package/lib/libMagickCore-7.Q16HDRI.10.dylib" "$RSVG_LIB" \
  $("$PKG_CONFIG" --static --libs gio-2.0 cairo cairo-gobject pangocairo harfbuzz) -lxml2 -lc++ \
  -framework CoreText -framework CoreGraphics -framework ApplicationServices -framework Foundation \
  -Wl,-exported_symbols_list,"$B/exports" -Wl,-dead_strip -Wl,-dead_strip_dylibs
strip -x "$B/svg.so"
codesign --force --sign - "$B/svg.so"

echo "== $ARCH: checks"
otool -L "$B/svg.so" | tail -n +2 | awk '{print $1}' | grep -vE '^(/usr/lib/|/System/Library/|@rpath/libMagickCore-7)' && { echo "links to something that is not in macOS or the package" >&2; exit 1; }
strings - "$B/svg.so" | grep -F "$HOME" | grep -vE "/prefix/(share|etc|lib|var|libexec|bin)" && { echo "has paths of this machine in it" >&2; exit 1; }
[ "$(lipo -archs "$B/svg.so")" = "$ARCH" ]
nm -m "$B/svg.so" | grep "weak external" | grep undefined && { echo "uses functions that macOS 11 does not have" >&2; exit 1; }

python3 -I "$HERE/notices.py" "$B" "$B/SVG-NOTICES.txt"
python3 -I "$HERE/repack.py" "$PACKAGE" "$CODERS/svg.so" "$B/svg.so" "$B/SVG-NOTICES.txt" "$OUT"
shasum -a 256 "$OUT"
