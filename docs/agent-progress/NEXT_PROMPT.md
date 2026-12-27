# Next: a picture for videos (NV12 surfaces in Metal)

Read first: `SPEC_BATCH_0200-2026-12-22.md`, the 2026-12-22 rows of `TEST_LOG.md` and `DECISIONS.md`. Grep the root `NOTES.md`
before proposing a boot-arg. iOS 16.7 (option A). User, 2026-12-22: take the hardware code of DC28088/Dana, always with credit, all
of it at once because it works for them; if it does not, Wi-Fi alone first. Agent fan-outs are welcome; `CLAUDE.md` rules apply.

## State (2026-12-22, 16:10)
- Phone: in fastboot, `userdata` = payload 0200 + hardware (26 of 26 chunks, 2026-12-22 16:50). Rollback `root/grow-test.raw`.
- **0200a booted once** (17:08, everything on), back by itself after 634 s; log analysed (`TEST_LOG.md`, last row). By the log: Wi-Fi joined and
  carried traffic, vibration sent 92 buzzes, Bluetooth controller up, **speaker failed**. 
- **Second boot of 0200a** (`logs/xnu-0200a-2.txt`), user: **all icons drawn**, vibration felt, Bluetooth with audio, "On My iPhone" shown.
  Open: (1) Wi-Fi: modem ERR-FATAL at 163 ms after the first `modemst1` read, 1 of 2 boots, never retried (DC28088 see it too, cause unknown to them);
  (2) saving to "On My iPhone" fails: `SaveToFiles` and `LocalStorageFileProvider` run, nothing in the log; the user's exact symptom is not known yet.
- **Speaker works** (fourth boot, 2026-12-23; with AirPods connected the sound goes there).
- **Wi-Fi cause found:** the modem died in every boot of an image after its first (`TEST_LOG.md`, last row). Fix `userland/hw/0003`, wland `f165a232...`,
  being flashed as 0200a-5. Proof needed: **two boots in a row of the same image**, both with `hyp_assign e1001000` and no modem ERR-FATAL.
- **0201a** `a0467c38...` = 0200a plus `sweetquiesce=1 sweetoslog=mediaserverd` (606 characters). Booted once: modem fix 0003 and the early Wi-Fi scan
  both held. `sweetquiesce=1` goes into every image from now on.
- **Open: SpringBoard hangs after an app uses the microphone** (Translate; `TEST_LOG.md`, last row): its main thread waits for the capture service.
  Next: the threads of mediaserverd in the freeze dump, `sweetfreeze_names=mediaserverd` (31 characters: drop `sweetoslog` and 6 more).
- **0202a** `5e4027ce...` (2026-12-27, kernel `~/Developer/ios-sweet-work/kernel-0191`) is the best image: Files saves, videos have sound, no media crash.
- **Open: videos have no picture.** backboardd's Metal refuses pixel format 500 (NV12, two planes). Seam: metal 0036's surface copy
  (`rwd_read_lock`, `rwd_copy_refresh`, `rwd_copy_make` in `redwooddrawable.m`): convert '420v'/'420f' to RGBA8 on the CPU there, range and
  matrix from the surface, bounds checked per plane, behind its own `sweetx` bit (0x800000 is free; the line stays at 607). DC28088 `9d16cc8` does this in their stack
  (`SweetNV12.h`; credit). Measure the cost of a frame. Needs a userdata flash.
- YouTube's "error licensing this video" is protected content: out of scope. Test with videos that are not music videos or films.
- Open, smaller: sound and vibration start after about 3 minutes; mediaserverd restarts without a crash record; bluetoothd aborts 6 times a boot;
  excprobe never printed `ready`; log of 0191: skip `0xc0084a44`.
- `tools/sweet-gpu-image.sh` needs `~/Developer/ios-sweet-work/bin` in PATH.
- Kernel: xnu 0185-0188 (`46a24d2`), CI run 51091826115 done, hash checked: `~/Developer/ios-sweet-work/kernel-0188/xnu-kernel`.
  0187 = the import, 0188 = fixes from its review + `sweethw=MASK` (1 Wi-Fi, 2 vibration, 4 speaker, 8 Bluetooth).
- Hardware userland: `tools/hw-build.sh` -> `~/Developer/ios-sweet-work/hw-userland/out`; firmware read from this phone (read-only)
  in `~/Developer/ios-sweet-work/firmware-sweet`, 38 files, hashes equal to the phone's. Never into git.
  `tools/metal-flash-test.sh` installs both (`tools/root-hardware.py`, `--undo` tested on a dummy root).
- Shim: GPU zap region moved to 0x97f15000, the address in the live DT. The old one (0x97715000) is inside the ADSP's region.
  `SWEET_ZAP_OLD=1` brings it back. The new address booted in 0200a.
- Metal: 0035 (0x40), 0036 (0x10000), 0037 (level/slice, 0x80), 0038, 0042 (shader disk cache, 0x8000), 0044 (line width 0x80000, leading suspect of
  the missing icons). Never 0x40 without 0x80.

## Reviews and tests (all done, host or static only)
- xnu 0187/0188 twice; metal 0035-0038, 0042 (lead), 0044: no blocker. Condition from 0037: `libredwoodair.dylib` and `RedwoodMetal` must come from
  the same build (`rwa_draw` grew); a mixed pair draws garbage even with the bits clear.
- Open notes, not for this boot: Depth16 above level 0 and LRZ; surfaces with several levels are not refused on import; the 0044 line log prints level 0's size.

## Steps
1. Done: the six patches are in `metal-build/donor`, payload in `metal-build/pay` (previous one: `pay-0199`), host tests pass (`TEST_LOG.md`).
2. Images are built (kernel 0188, @2x, `sweetgpu_share=15 sweetx=0xf80ff`, 600-602 of 607 characters), in `shim/out/`:
   `shim-boot-0200a.img` `30badf75...` = `sweethw=0xf`, everything on; `shim-boot-0200b.img` `bb17c5d1...` = `sweethw=0`, to bisect;
   `shim-boot-0200z.img` `e337519a...` = old zap address and `sweethw=0xb` (no speaker), if the GPU does not come up with 0200a.
   They need the payload of step 1 in `userdata`; with payload 0199 the bits 0x40 and up of `sweetx` do nothing in Metal.
3. **Start here:** the picture of videos (State above): host test of the conversion, metal patch, review, flash, boot. Then the microphone hang.
4. The user looks at: wallpaper, Control Center icons, blur, Files; from minute 2: Settings > Wi-Fi, a tap's vibration, sound, Bluetooth.
   Log: `|hwrun|`, `SWEET SMMU`, `SWEET RPMH`, `SWEET BT`, `SWEET HAPTIC`, `SWEET AMP`, `SWEET AUDIOHAL`, `SWEET ENV`, `ZAP`.
5. If a boot fails: bisect with `sweethw=`, then `sweetx=`, then `SWEET_ZAP_OLD=1` (never together with bit 4: the audio firmware would land on
   the live zap). The VirtualAudio move is on disk; `sweethw=0` or `=1` undoes it (2, 4 and 8 need it).
6. TEST_LOG rows, FEATURE_MATRIX, then metal 0039-0041, 0043.

## Known gaps
- Wi-Fi: DC28088 report a modem crash on about 1 boot in 3. Wi-Fi joined a network on this phone on 2026-11-02 with their kernel.
- Speaker: about 6 dB under Xiaomi's level on purpose (attenuation 9 dB from full scale; their profile is at 2.75) (its loudness protection runs in Android). Microphone, calls and SIM: off, not ported.
- `gpuprobe` text and `docs` still name the zap region by its DT node name in places.
