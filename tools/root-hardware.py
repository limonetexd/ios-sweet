#!/usr/bin/env python3
"""Put the hardware batch (xnu 0187) into a mounted iOS root, or take it out.

  python3 -I tools/root-hardware.py MOUNTED_ROOT HW_DIR [--undo]

HW_DIR is what tools/hw-build.sh made (out/ and firmware/). Installs the Wi-Fi daemon, the speaker
daemon with the ADSP, sensor and amplifier files, SweetAudio.driver and the BlueTool stand-in, and edits
five things in launchd's merged plist: two new jobs, bluetoothd's transport, mediaserverd's exception probe and Apple's
own CommCenter job, which launchd starts only with a /baseband node in the device tree (SWEET_SIM=1 in sweet-gpu-image.sh).
For it Apple's modem file, already in the root, is unpacked where iOS looks. Mobile data stays off (ipa.off). Each job ends at once unless boot-arg sweethw has its bit (1 Wi-Fi, 4 speaker). Originals are kept once as *.pre-hw and --undo puts them back.
Run again it changes nothing.
"""
import filecmp
import hashlib
import os
import plistlib
import shutil
import sys
import zipfile

PLIST = 'System/Library/xpc/launchd.plist'
BLUETOOL = 'usr/sbin/BlueTool'
DRIVER = 'System/Library/Audio/Plug-Ins/HAL/SweetAudio.driver'
JOBS = {
    # 45 s: the touch driver casts its supply vote at 45 s, and a failed vote of anybody closes that door
    'wland': (['/var/local/bin/hwrun', '1', '45', '/var/local/wland.log', '/var/local/bin/wland', 'auto'],
              {'WLAND_STDOUT': '1'}),
    # The attenuation counts from full scale and Xiaomi's music profile is already at 2.75 dB, so 9 is
    # about 6 dB under their level: their loudness protection runs in Android, not here.
    # DC28088 brings the audio DSP up 60 s after the modem, never at the same time
    'speaker': (['/var/local/bin/hwrun', '4', '105', '/var/local/adsp-speaker.log', '/var/local/bin/wland-speaker', 'adsp', '0'],
                {'WLAND_SPEAKER_SERVICE': '1', 'WLAND_PCM_DELAY_MS': '15000',
                 'WLAND_SPEAKER_ATTEN_DB': '9'}),
}
BT = '/System/Library/LaunchDaemons/com.apple.bluetoothd.plist'
MEDIA = '/System/Library/LaunchDaemons/com.apple.mediaserverd.plist'
LOCAL = 'private/var/local/'
COMM = '/System/Library/LaunchDaemons/com.apple.CommCenter.plist'
BBFW = 'usr/standalone/update/Mav17.Release.bbfw'
# iOS looks for the modem's files under /private/preboot/<boot manifest hash of tools/mkadt.py> (DC28088's notes)
MAV = 'usr/standalone/firmware/Baseband/Mav17'
MAV_PREBOOT = 'private/preboot/%s/usr/local/standalone/firmware/Baseband/Mav17' % (
    hashlib.sha384(b'sweet boot manifest').hexdigest().upper())


def key(name):
    return '/System/Library/LaunchDaemons/org.ios-sweet.%s.plist' % name


def main():
    args = [a for a in sys.argv[1:] if a != '--undo']
    if len(args) != 2:
        sys.exit(__doc__)
    root, hw = args
    path = lambda p: os.path.join(root, p)
    out = lambda p: os.path.join(hw, 'out', p)
    fw = lambda p: os.path.join(hw, 'firmware', p)
    for p in (PLIST, BLUETOOL, LOCAL + 'fw/modem/modem.mdt', LOCAL + 'fw/rmtfs/modemst1.img'):
        if not os.path.exists(path(p)):
            sys.exit('missing in the root: ' + p)

    if '--undo' in sys.argv[1:]:
        for p in (PLIST, BLUETOOL):     # contents only: the file keeps its owner and mode
            if os.path.exists(path(p + '.pre-hw')):
                shutil.copyfile(path(p + '.pre-hw'), path(p))
        if os.path.isdir(path(DRIVER)):  # ours; mediaserverd loads whatever is in that folder
            shutil.rmtree(path(DRIVER))
        on, off = (path('Library/Audio/Plug-Ins/' + d + '/VirtualAudio.plugin') for d in ('HAL', 'HAL.disabled'))
        if os.path.isdir(on) and not os.path.exists(off):       # xnu 0187 moved it in, on disk
            os.makedirs(os.path.dirname(off), exist_ok=True)
            os.rename(on, off)
        if os.path.islink(path(MAV_PREBOOT)):
            shutil.rmtree(path('/'.join(MAV_PREBOOT.split('/')[:3])))
        if os.path.isdir(path(MAV)):
            shutil.rmtree(path(MAV))
        print('hardware: launchd.plist, BlueTool and the audio plug-ins as before; the files in /var/local stay, nothing starts them')
        return

    put = [(out('wland'), LOCAL + 'bin/wland', 0o755), (out('wland-speaker'), LOCAL + 'bin/wland-speaker', 0o755),
           (out('hwrun'), LOCAL + 'bin/hwrun', 0o755), (out('excprobe.dylib'), LOCAL + 'lib/excprobe.dylib', 0o755), (out('netsvc'), LOCAL + 'bin/netsvc', 0o755),
           (fw('awinic/aw882xx_pid_2032_acf.bin'), LOCAL + 'fw/awinic/aw882xx_pid_2032_acf.bin', 0o644)]
    put += [(fw('adsp/' + n), LOCAL + 'fw/adsp/' + n, 0o644) for n in sorted(os.listdir(fw('adsp')))]
    # The ADSP's sensors process stops the whole DSP, sound included, when it finds no configuration:
    # /vendor/etc/sensors, /vendor/lib/rfsa/adsp and six files of /sys/devices/soc0, all from this phone
    for top in ('sensors', 'dsp', 'soc0'):
        found = [os.path.relpath(os.path.join(d, n), fw('')) for d, _, names in os.walk(fw(top)) for n in names]
        if not found:
            sys.exit('missing in the firmware: ' + top)
        put += [(fw(n), LOCAL + 'fw/' + n, 0o644) for n in sorted(found)]
    put += [(out('SweetAudio.driver/' + n), DRIVER + '/' + n, m)
            for n, m in (('SweetAudio', 0o755), ('Info.plist', 0o644))]
    changed = 0
    if not os.path.exists(path(BLUETOOL + '.pre-hw')):
        shutil.copy2(path(BLUETOOL), path(BLUETOOL + '.pre-hw'))
    put.append((out('BlueTool'), BLUETOOL, 0o755))
    for src, dst, mode in put:
        if os.path.exists(path(dst)) and filecmp.cmp(src, path(dst), shallow=False):
            continue
        os.makedirs(os.path.dirname(path(dst)), exist_ok=True)
        shutil.copyfile(src, path(dst))
        os.chmod(path(dst), mode)
        changed += 1
    open(path(LOCAL + 'ipa.off'), 'a').close()
    if os.path.exists(path(LOCAL + 'cell.off')):    # wland leaves the SIM off by itself without sweetbb=1
        os.remove(path(LOCAL + 'cell.off'))
        changed += 1
    with zipfile.ZipFile(path(BBFW)) as z:
        os.makedirs(path(MAV), exist_ok=True)
        for i in z.infolist():
            if '/' in i.filename:
                sys.exit('unexpected name in the modem file: ' + i.filename)
            dst = path(MAV + '/' + i.filename)
            if not os.path.exists(dst) or os.path.getsize(dst) != i.file_size:
                with open(dst, 'wb') as f:
                    f.write(z.read(i))
                changed += 1
    if not os.path.islink(path(MAV_PREBOOT)):
        os.makedirs(os.path.dirname(path(MAV_PREBOOT)), exist_ok=True)
        os.symlink('/' + MAV, path(MAV_PREBOOT))
        changed += 1

    with open(path(PLIST), 'rb') as f:
        config = plistlib.load(f)
    jobs = config['LaunchDaemons']
    before = plistlib.dumps(config, fmt=plistlib.FMT_BINARY)
    for name, (argv, env) in JOBS.items():
        jobs[key(name)] = {'Label': 'org.ios-sweet.' + name, 'Program': argv[0], 'ProgramArguments': argv,
                           'EnvironmentVariables': env, 'RunAtLoad': True, 'UserName': 'root',
                           # or iOS kills hwrun as idle when memory runs short, and the sound with it (boot 0203b)
                           'EnablePressuredExit': False, 'EnableTransactions': False, 'AbandonProcessGroup': True}
    # it aborts whenever a video starts: have it say why, on stderr (read with boot-arg sweetoslog=mediaserverd)
    jobs[MEDIA].setdefault('EnvironmentVariables', {}).update(
        DYLD_INSERT_LIBRARIES='/private/var/local/lib/excprobe.dylib', CFLOG_FORCE_STDERR='1')
    with open(path(COMM[1:]), 'rb') as f:
        jobs[COMM] = plistlib.load(f)
    if jobs[COMM].get('_LimitLoadToDeviceTree') != 'baseband':
        sys.exit('CommCenter would start without the /baseband node')
    env = jobs[BT].setdefault('EnvironmentVariables', {})
    env['BT_HCI_TRANSPORT'] = 'H4BC:POSIX:com.apple.uart.bluetooth,3000000'
    env.pop('BT_DEVICE_ADDRESS', None)
    after = plistlib.dumps(config, fmt=plistlib.FMT_BINARY)
    if after != before:
        if not os.path.exists(path(PLIST + '.pre-hw')):
            shutil.copy2(path(PLIST), path(PLIST + '.pre-hw'))
        with open(path(PLIST), 'wb') as f:
            f.write(after)
        changed += 1
    print('hardware: %d files changed, %d launchd jobs' % (changed, len(jobs)))


main()
