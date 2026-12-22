#!/usr/bin/env python3
"""Let the iOS 16 Collections wallpapers load at 750x1624 @2x (SWEET_SCALE=2).

  python3 -I tools/root-wallpaper-2x.py MOUNTED_ROOT [--undo]

The root ships them only for the screen class 375w-812h@3x~iphone, and WallpaperKit looks for the
class of the running screen, 375w-812h@2x~iphone. Their .ca packages are laid out in points, so the
same package serves both. Next to each @3x bundle this adds an @2x one: relative links to the @3x
bundle's packages, and its Wallpaper.plist with the other logicalScreenClass. Only adds files; run
again it changes nothing. --undo removes what it added (a bundle that holds links).
"""
import os
import plistlib
import shutil
import sys

HAVE, WANT = '375w-812h@3x~iphone', '375w-812h@2x~iphone'


def main():
    undo = '--undo' in sys.argv[1:]
    args = [a for a in sys.argv[1:] if a != '--undo']
    if len(args) != 1:
        sys.exit(__doc__)
    top = os.path.join(args[0], 'Library/Wallpaper/Collections')
    if not os.path.isdir(top):
        sys.exit('no %s' % top)
    added = kept = removed = 0
    for where, dirs, _ in os.walk(top):
        for name in sorted(d for d in dirs if d.endswith('-' + HAVE + '.wallpaper')):
            old = os.path.join(where, name)
            new = os.path.join(where, name.replace(HAVE, WANT))
            if undo:
                if os.path.isdir(new) and any(os.path.islink(os.path.join(new, e)) for e in os.listdir(new)):
                    shutil.rmtree(new)
                    removed += 1
                continue
            if os.path.exists(new):
                kept += 1
                continue
            with open(os.path.join(old, 'Wallpaper.plist'), 'rb') as f:
                info = plistlib.load(f)
            if info.get('logicalScreenClass') != HAVE:
                sys.exit('%s: logicalScreenClass is %r' % (old, info.get('logicalScreenClass')))
            info['logicalScreenClass'] = WANT
            os.mkdir(new, 0o755)
            for entry in os.listdir(old):
                if entry != 'Wallpaper.plist':
                    os.symlink(os.path.join('..', name, entry), os.path.join(new, entry))
            with open(os.path.join(new, 'Wallpaper.plist'), 'wb') as f:
                plistlib.dump(info, f, fmt=plistlib.FMT_BINARY)
            added += 1
    print('wallpaper @2x: %d added, %d already there, %d removed' % (added, kept, removed))


main()
