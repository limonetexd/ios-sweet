# Next: finish batch 0200 (graphics + all the hardware), flash it, boot it at @2x

Read first: `SPEC_BATCH_0200-2026-12-22.md`, the 2026-12-22 rows of `TEST_LOG.md` and `DECISIONS.md`. Grep the root `NOTES.md`
before proposing a boot-arg. iOS 16.7 (option A). User, 2026-12-22: take the hardware code of DC28088/Dana, always with credit, all
of it at once because it works for them; if it does not, Wi-Fi alone first. Agent fan-outs are welcome; `CLAUDE.md` rules apply.

## State (2026-12-22, 16:10)
- Phone: in fastboot, `userdata` = payload 0199, good. Rollback `root/grow-test.raw`.
- Kernel: xnu 0185-0188 (`46a24d2`), CI run 51091826115 done, hash checked: `~/Developer/ios-sweet-work/kernel-0188/xnu-kernel`.
  0187 = the import, 0188 = fixes from its review + `sweethw=MASK` (1 Wi-Fi, 2 vibration, 4 speaker, 8 Bluetooth).
- Hardware userland: `tools/hw-build.sh` -> `~/Developer/ios-sweet-work/hw-userland/out`; firmware read from this phone (read-only)
  in `~/Developer/ios-sweet-work/firmware-sweet`, 38 files, hashes equal to the phone's. Never into git.
  `tools/metal-flash-test.sh` installs both (`tools/root-hardware.py`, `--undo` tested on a dummy root).
- Shim: GPU zap region moved to 0x97f15000, the address in the live DT. The old one (0x97715000) is inside the ADSP's region.
  `SWEET_ZAP_OLD=1` brings it back. **Not booted yet: first suspect if the GPU does not come up.**
- Metal: 0035 (0x40), 0036 (0x10000), 0038, 0044 (line width 0x80000, leading suspect of the missing icons) written, host tests pass.
- Nothing of 0185-0188, of the daemons or of metal 0035-0044 has run on the phone.

## In progress (agents; if they are gone, check the files and relaunch)
- Metal writer in `metal-build-0200`: 0037 (level/slice, 0x80; needed before 0x40 is turned on) and 0042 (shader disk cache, 0x8000).
- Reviews done: xnu 0187/0188 twice, metal 0035/0036/0038/0044 (no blocker; the seed doubt on 0036 is settled: `SweetSurface.cpp` bumps it at every
  write unlock, in a page all clients share).

## Steps
1. Apply review fixes. Apply 0035, 0036, 0037, 0038, 0042, 0044 in `metal-build/donor`; `tools/metal-build.sh ios`, `driver`, `test`, `payload`.
2. Images are built (kernel 0188, @2x, `sweetgpu_share=15 sweetx=0xf80ff`, 600-602 of 607 characters), in `shim/out/`:
   `shim-boot-0200a.img` `30badf75...` = `sweethw=0xf`, everything on; `shim-boot-0200b.img` `bb17c5d1...` = `sweethw=0`, to bisect;
   `shim-boot-0200z.img` `e337519a...` = old zap address and `sweethw=0xb` (no speaker), if the GPU does not come up with 0200a.
   They need the payload of step 1 in `userdata`; with payload 0199 the bits 0x40 and up of `sweetx` do nothing in Metal.
3. Flash with `tools/metal-flash-test.sh` (standing approval; product `sweet`; needs-recovery-path). USB wedges after it: Power + Volume down.
4. The user looks at: wallpaper, Control Center icons, blur, Files; from minute 2: Settings > Wi-Fi, a tap's vibration, sound, Bluetooth.
   Log: `|hwrun|`, `SWEET SMMU`, `SWEET RPMH`, `SWEET BT`, `SWEET HAPTIC`, `SWEET AMP`, `SWEET AUDIOHAL`, `SWEET ENV`, `ZAP`.
5. If a boot fails: bisect with `sweethw=`, then `sweetx=`, then `SWEET_ZAP_OLD=1` (never together with bit 4: the audio firmware would land on
   the live zap). The VirtualAudio move is on disk; `sweethw=0` or `=1` undoes it (2, 4 and 8 need it).
6. TEST_LOG rows, FEATURE_MATRIX, then metal 0039-0041, 0043.

## Known gaps
- Wi-Fi: DC28088 report a modem crash on about 1 boot in 3. Wi-Fi joined a network on this phone on 2026-11-02 with their kernel.
- Speaker: about 6 dB under Xiaomi's level on purpose (attenuation 9 dB from full scale; their profile is at 2.75) (its loudness protection runs in Android). Microphone, calls and SIM: off, not ported.
- `gpuprobe` text and `docs` still name the zap region by its DT node name in places.
