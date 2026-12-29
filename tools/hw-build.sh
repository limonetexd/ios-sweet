#!/bin/bash
# Build the userland of the hardware batch (xnu 0187): Wi-Fi, speaker, Bluetooth, audio plug-in.
#   tools/hw-build.sh            -> $HW_WORK/out, the input of tools/root-hardware.py and of SWEET_HW=
# Nothing of it is kept in this repository. Sources, pinned (docs/agent-progress/RESEARCH_LEDGER.md):
#   Yofuness/ios-flame f09fdb58 (MIT)  phone/wifi, phone/tools/netsvc.m
#   DC28088/ios-sweet a669078 (no licence file, used with credit)  the Sweet patches on top, BlueTool stub, SweetAudio.driver,
#     the sensor client (ios-redfin, MIT)
# Firmware is read from the user's own phone into $HW_FW and never goes into git.
set -eu
REPO=$(cd "$(dirname "$0")/.." && pwd)
H=${HW_WORK:-$HOME/Developer/ios-sweet-work/hw-userland}
FW=${HW_FW:-$HOME/Developer/ios-sweet-work/firmware-sweet}
FLAME=f09fdb58a2c074d131072947b247240532b7d97d
DC=a669078
mkdir -p "$H/out/SweetAudio.driver"
cd "$H"
if [ ! -d donor ]; then
	git init -q donor
	git -C donor fetch -q --depth 1 https://github.com/Yofuness/ios-flame.git "$FLAME"
	git -C donor checkout -q FETCH_HEAD
fi
[ "$(git -C donor rev-parse HEAD)" = "$FLAME" ]
mkdir -p dc
git -C "$REPO" archive "$DC" userspace/wifi userspace/adsp userspace/bt userspace/audio userspace/sensors \
	tools/adt.py tools/adt-add-haptics.py tools/adt-add-bluetooth.py tools/adt-add-baseband.py | tar xf - -C dc
[ -e firmware ] || ln -s "$FW" firmware

tree() {	# NAME PATCH...: a fresh clone of the donor with the patches, once per patch set
	local name=$1 sum p
	shift
	sum=$(cat "$@" | shasum -a 256 | cut -c1-16)
	[ -d "$name-$sum" ] && { echo "$name-$sum"; return; }
	git clone -q --shared donor "$name-$sum.tmp" 2>/dev/null
	for p in "$@"; do git -C "$name-$sum.tmp" apply "$p"; done
	mv "$name-$sum.tmp" "$name-$sum"
	echo "$name-$sum"
}
wifi=$(tree wifi "$H"/dc/userspace/wifi/wland-0239/000[1-8]-*.patch "$REPO"/userland/hw/0001-wland-ios-sweet.patch \
	"$REPO"/userland/hw/0003-wland-rmtfs-boot-session.patch "$REPO"/userland/hw/0005-wland-cell-needs-bridge.patch)
spk=$(tree speaker "$H"/dc/userspace/wifi/patches/000[1-9]-*.patch "$H"/dc/userspace/wifi/patches/001[0-8]-*.patch \
	"$REPO"/userland/hw/0002-speaker-safe-start.patch "$REPO"/userland/hw/0004-speaker-sensors.patch)
cp dc/userspace/adsp/{sweet_pcm.c,sweet_pcm.h,sweet_pcm_levels.h,sweet_pcm_fifo.h,sweet_aw2032.c,sweet_aw2032.h,sweet_amp_ctl.h} "$spk/phone/wifi/"
mkdir -p "$spk/phone/sensors"
cp dc/userspace/sensors/* "$spk/phone/sensors/"
SENSORS=(sns_run.c dm_fusion.c sensor.c sns.c pb.c sns_link.c)

ios() { xcrun --sdk iphoneos clang -target arm64-apple-ios16.0 -O2 -Wall -Wextra -Wno-unused-parameter "$@"; }
COMMON=(wland.c smem.c pmem.c glink.c link.c qmi.c rmtfs.c pdmapper.c tftp.c scm.c wlfw.c radio.c ipnet.c bridge.c cell.c)
(cd "$wifi/phone/wifi" && ios -o "$H/out/wland" "${COMMON[@]}")
(cd "$spk/phone/wifi" && ios -o "$H/out/wland-speaker" "${COMMON[@]}" adspedge.c adsp_smmu.c fastrpc.c sweet_apr.c sweet_pcm.c sweet_aw2032.c \
	"${SENSORS[@]/#/../sensors/}" -lm)
ios -fobjc-arc -framework Foundation -framework SystemConfiguration -o out/netsvc "$wifi/phone/tools/netsvc.m"
ios -o out/BlueTool dc/userspace/bt/bluetool-stub.c
ios -o out/hwrun "$REPO/userland/hw/hwrun.c"
ios -bundle -framework CoreFoundation -o out/SweetAudio.driver/SweetAudio dc/userspace/audio/sweet_audio_plugin.c
cp dc/userspace/audio/Info.plist out/SweetAudio.driver/
ios -fobjc-arc -dynamiclib -install_name /private/var/local/lib/excprobe.dylib -framework Foundation -o out/excprobe.dylib "$REPO/userland/hw/excprobe.m"
sign() { codesign -f -s - --pagesize 4096 "$@"; }
sign out/wland out/wland-speaker out/hwrun out/excprobe.dylib out/SweetAudio.driver/SweetAudio
sign --entitlements "$wifi/phone/tools/netsvc-ents.plist" out/netsvc
sign --entitlements dc/userspace/bt/bluetool.entitlements out/BlueTool
codesign --verify --strict out/wland out/wland-speaker out/hwrun out/excprobe.dylib out/netsvc out/BlueTool out/SweetAudio.driver/SweetAudio
(cd out && shasum -a 256 wland wland-speaker hwrun excprobe.dylib netsvc BlueTool SweetAudio.driver/SweetAudio SweetAudio.driver/Info.plist > SHA256SUMS)
echo "hw: $H/out"
