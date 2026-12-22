# Next: finish batch 0200, flash it, boot it at @2x

Read first: `SPEC_BATCH_0200-2026-12-22.md` (what and why), the last two rows of `TEST_LOG.md` (boots 0199c and 0199n).
Grep the root `NOTES.md` before proposing a boot-arg. Work continues on iOS 16.7 (option A of the survey).
User, 2026-12-22: agent fan-outs are welcome; `CLAUDE.md` rules still apply. Tiny hitches at animation start at @2x: they matter (the user
corrected this), so metal 0042 (shader disk cache) comes right after 0036.

## State (2026-12-22, 15:45)
- Phone: in fastboot, `userdata` = payload 0199 (26 of 26 chunks), good. Rollback `root/grow-test.raw`.
- `gpu` on GitHub has xnu 0185 + 0186; kernel CI run **51085219460** (`gh run view`). Metal 0038 and `userland/fpfix` are in too.
- Not to be booted: 0199a, 0199b, 0199v, 0199m (metal 0031 overflow with `sweetx` bit 0x04; fixed by metal 0038).
- Everyday image today: `shim/out/shim-boot-0199d.img` (@2x, `sweetgpu_share=15 sweetx=0x3b`): no striped icons.

## In progress (agents; if they are gone, check the files and relaunch from the spec)
- Metal 0035 (viewport, 0x40) and 0036 (surface copies, 0x10000), in the clone `~/Developer/ios-sweet-work/metal-build-0200`
  (`donor` HEAD e25dd8d = 0001-0034). Output: `userland/metal/0035-*.patch`, `0036-*.patch`, new metaltest items.
- Investigation: why CAShapeLayers of the `.ca` packages never draw (battery ones do). Read only.

## Steps
1. Review 0035 and 0036 (`reviewer`, opus), then apply 0035, 0036, 0038 in `metal-build/donor`, and run
   `tools/metal-build.sh ios`, `driver`, `test`, `payload`. `payload` now also carries `fpfix.dylib`.
2. Download the kernel of run 51085219460, check it against its `SHA256SUMS`, build image 0200a at `SWEET_SCALE=2`:
   the 0199c line with `sweetgpu_share=15 sweetx=0x7007f` (0x3f + viewport 0x40 + copies 0x10000 + fpfix 0x20000 +
   luma 0x40000). Limit 607 characters. Unset `SWEET_SERIAL` for the image builder.
3. Flash with `tools/metal-flash-test.sh` (standing approval; product `sweet`; rung needs-recovery-path). It now also adds
   the @2x wallpaper bundles (`tools/root-wallpaper-2x.py`). USB wedges after every flash (6 of 6): the user holds
   Power + Volume down.
4. The user looks at: Collections wallpaper at @2x, Control Center icons, blur, Files > Browse. Log: `SWEET ENV`, `fpfix`,
   `SWEET GPU: pll0` (L 0x43 = 1300 MHz PLL = 650 MHz GPU; 0x2c = 430), `busy=` in SWEET FTRACE, copy lines of 0036.
5. TEST_LOG rows, then the next metal patches in the spec's order (0037, 0039 to 0043).

## Later, each its own phase, in this order (asked by the user on 2026-12-22)
1. Vibration (AW8624), 2. Wi-Fi (WCN3990), 3. speaker (ADSP + AW882xx), 4. Bluetooth. All work on this phone model in
`gpu-dana` (their claim; not run by us). DC28088's code has no licence: the user decides whether to use it.
5. MapKit SnapshotService sig 11.
