#!/bin/sh
# tbx606: PowerVR workarounds, as in the Tab M10 HD (X306F) and Redmi 9C ports.
# UC_SHAPE_MIPMAPS fixes the thin vertical line through UI toolkit shapes
# (icons, sliders); the glyph cache workaround avoids corrupted text.
export UC_SHAPE_MIPMAPS=1
export QT_ENABLE_GLYPH_CACHE_WORKAROUND=1
