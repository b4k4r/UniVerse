#!/usr/bin/env python3
"""Regenerates the Android launcher and notification icons from the legacy UniVerse icon.

    python3 tool/launcher/generate.py      (run from app/, needs Pillow)

Writes the legacy square icon (ic_launcher.png) for old launchers and an
adaptive icon for Android 8+: lavender background (#C9C5F4, from
legacy/dist/icon512.png) and the indigo cap foreground (icon_foreground.png,
cap kept inside the 66 dp safe zone).
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
RES = HERE.parent.parent / 'android/app/src/main/res'
BACKGROUND = '#C9C5F4'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

legacy = Image.open(HERE / 'icon512.png').convert('RGB')
foreground = Image.open(HERE / 'icon_foreground.png').convert('RGBA')
for name, scale in DENSITIES.items():
    mip = RES / f'mipmap-{name}'
    mip.mkdir(parents=True, exist_ok=True)
    legacy.resize((round(48 * scale),) * 2, Image.LANCZOS).save(mip / 'ic_launcher.png')
    foreground.resize((round(108 * scale),) * 2, Image.LANCZOS).save(mip / 'ic_launcher_foreground.png')

(RES / 'mipmap-anydpi-v26').mkdir(exist_ok=True)
(RES / 'mipmap-anydpi-v26/ic_launcher.xml').write_text('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
(RES / 'values').mkdir(exist_ok=True)
(RES / 'values/ic_launcher_colors.xml').write_text(f'''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">{BACKGROUND}</color>
</resources>
''')
# Notification small icon: Android draws only the alpha channel (white
# silhouette), so a full-colour launcher icon shows up as a plain disc.
cap = foreground.crop(foreground.getbbox())
alpha = cap.getchannel('A')
for name, scale in DENSITIES.items():
    size = round(24 * scale)
    inner = round(22 * scale)
    w = inner
    h = round(cap.height * inner / cap.width)
    a = alpha.resize((w, h), Image.LANCZOS)
    icon = Image.new('RGBA', (size, size), (255, 255, 255, 0))
    white = Image.new('RGBA', (w, h), (255, 255, 255, 255))
    icon.paste(white, ((size - w) // 2, (size - h) // 2), a)
    out = RES / f'drawable-{name}'
    out.mkdir(parents=True, exist_ok=True)
    icon.save(out / 'ic_notification.png')
print('launcher + notification icons written to', RES)
