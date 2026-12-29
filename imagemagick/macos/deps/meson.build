# What librsvg needs, as static libraries. The .wrap files pin every source by hash.
# zlib, libxml2 and iconv come from macOS. Text goes through CoreText, so there is no fontconfig or FreeType.
project('convertsave-svg-deps', 'c', 'cpp', 'objc', version: '1', meson_version: '>= 1.3.0',
  default_options: ['default_library=static', 'buildtype=release', 'wrap_mode=default',
    'force_fallback_for=pango,cairo,glib,harfbuzz,fribidi,pixman,libpng,pcre2,libffi,proxy-libintl',
   
    'glib:tests=false', 'glib:introspection=disabled', 'glib:nls=disabled', 'glib:sysprof=disabled',
    'cairo:tests=disabled', 'cairo:png=enabled', 'cairo:zlib=enabled', 'cairo:quartz=enabled', 'cairo:freetype=disabled', 'cairo:fontconfig=disabled',
    'cairo:xlib=disabled', 'cairo:xcb=disabled', 'cairo:symbol-lookup=disabled', 'cairo:spectre=disabled',
    'pixman:tests=disabled', 'pixman:demos=disabled', 'pixman:gtk=disabled', 'pixman:openmp=disabled',
    'harfbuzz:coretext=enabled', 'harfbuzz:freetype=disabled', 'harfbuzz:glib=enabled', 'harfbuzz:gobject=disabled',
    'harfbuzz:icu=disabled', 'harfbuzz:cairo=disabled', 'harfbuzz:tests=disabled', 'harfbuzz:docs=disabled', 'harfbuzz:utilities=disabled', 'harfbuzz:introspection=disabled',
    'fribidi:tests=false', 'fribidi:docs=false', 'fribidi:bin=false',
    'pango:freetype=disabled', 'pango:fontconfig=disabled', 'pango:cairo=enabled', 'pango:introspection=disabled',
    'pango:build-testsuite=false', 'pango:build-examples=false',
    'libpng:tests=false'])
dependency('pangocairo')
dependency('cairo-gobject')
dependency('gio-2.0')
