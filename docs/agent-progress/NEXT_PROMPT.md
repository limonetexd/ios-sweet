# Next: flash a known root, boot batch 0199, then batch 0200 (option A, pending the user's yes)

Read first: `UPSTREAM_SURVEY-2026-12-22.md` (what others finished, our gaps, options A/B/C). Older A/B results are only in
the root `NOTES.md`: grep it before proposing a boot-arg (`ca_vbl` and `sweetfb_bind` were already tried there).

State 2026-12-22 (research only; nothing booted or flashed that day):
- Phone in fastboot (`f492cad9`). Its `userdata` is **unverified**: the 0199m flash started 2026-12-06 19:15 and no
  result was recorded. Do not boot iOS from it before reflashing.
- Never booted: 0198a, 0199m, 0199a. Not reviewed: xnu 0184, metal 0031-0034.
- Kernel 0184 is built and its hash checked: `~/Developer/ios-sweet-work/kernel-0184/xnu-kernel/kernel.development.sweet`
  (`3c3b25c8...`, CI 47683930304). The Mesa alias patch is inside `userland/metal/0032-buffer-texture.patch`
  (donor path `tools/mesa/freedreno-alias.patch`); nothing is missing.
- Images: `root/b2-0189.raw` (payload 0199 inside), `root/0199m.simg`, rollback `root/grow-test.raw`;
  `shim/out/shim-boot-0199m.img` (`ed3a7d86...`, kernel 0183, `sweetx=0x3c`, `sweetgpu_share=31`).
- User: no agent armies (usage limits); lead only, 1-2 cheap spawns.

## Step 0: the user picks A, B or C (survey section 7). The steps below are A.

## Step 1: batch 0199 on the phone, user present
1. Review the 0184 and 0031-0034 diffs. Build 0199a = the 0199m line with kernel 0184 and `sweetx=0x3f`.
2. Flash with `tools/metal-flash-test.sh` (`b2-0189.raw`, image 0199m). Rung: needs-recovery-path. Product must be `sweet`,
   rollback must exist. USB wedges after every flash (5 of 5): the user presses Power + Volume down.
3. Boot 0199m (RAM). The user looks at: lock-screen and Control Center icons, wallpaper, widgets, thumbnails.
   Icons that are diagonal or garbled where they were missing = xnu 0183's rounding shears them (survey section 4);
   the log then has `rows A -> B (sweetgpu_share bit 16)`. Then use `sweetgpu_share=15` until batch 0200.
4. Boot 0199a (RAM): `SWEET FTRACE` lines and the user's eye on scrolling. Then the same plus `ca_vbl=1`
   (605 of 607 characters), for vsync on the current pipeline.

## Step 2: batch 0200, one build, each fix behind its own `sweetx` bit
1. Keep the client's surface row and give the GPU an aligned copy, refreshed when the surface changes: 6-key images with
   32-byte rows, and the 8-byte (RGhA) surfaces of widgets and thumbnails. Replaces the rounding of 0182/0183.
2. Frames: `SwapWait` waits until the frame has been read, with a time limit; present as soon as the GPU is done.
   `SwapEnd` must still return at once. Decide after the 0199a trace.
3. `newTextureViewWithPixelFormat:`: log callers, then a whole-texture view in another format.
4. Shader disk cache: `-Dshader-cache`, a writable directory, and a size limit.
5. Files: `fpfix`-style patch for `fileproviderd` only (MIT, record it in the ledger before importing).
Not in 0200: cull mode, winding, fill mode, depth bias, blend colour, visibility result (metaltest items first).

## Separate phases (each its own session)
- Hardware from `gpu-dana` into `gpu`, one piece per phase: haptics (AW8624), Bluetooth, speaker, sleep, sensors, calls.
  DC28088's code has no licence file: settle that first (survey section 6).
- Wi-Fi (user, 2026-12-05). References: `gpu-dana`, `yofuness-sunfish/docs/features/wifi.md`.
- Unexplained crashes: MapKit SnapshotService sig 11, driverkitd sig 9 (`RESEARCH_CRASH_CENSUS-2026-12-06.md`).

Stop after each boot; TEST_LOG row; rewrite this file.
