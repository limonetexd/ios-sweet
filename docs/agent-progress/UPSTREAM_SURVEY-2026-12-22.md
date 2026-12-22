# Upstream survey 2026-12-22: what others finished, what we downloaded, what we still lack

User, 2026-12-22: find and download what is already done, then see what is missing.
Earlier surveys: `UPSTREAM_STATUS-2026-11-28.md`, `UPSTREAM_STATUS-2026-12-04.md`.

Method: GitHub API, shallow clones (source only, nothing from them was built or run), our source, our logs, our
iOS 16.7.16 shared cache (`ipsw`, static). "Works" about another project is its author's claim on their phone.
Nothing was booted, flashed or changed on our phone that day.

## 1. Downloaded: `~/Developer/ios-sweet-work/upstream-2026-12/` (212 MB, 13 repositories, commits in `CLONES.tsv`)

| Folder | What it is | Licence | Use for us |
| --- | --- | --- | --- |
| `yofuness-sunfish` | iOS **16.7.16** on the Pixel 4a: same SoC family (SM7150), same GPU (A618), same iOS build as ours, built on ios-sweet patches | MIT | Best source: measured frame rates, documented fixes, tools |
| `kedy-ios-sweet` | Our exact phone. DC28088 `main` + 34 commits (iOS 26 work) | none | Reference for fixes in a Metal driver from the same donor as ours |
| `sunfish-kernel`, `sunfish-device` | iOS **27.3** on the Pixel 4a, HakiOS tree (xnu-12377) | APSL-2.0 or MIT, file by file (GPL-2.0 for U-Boot) | Base for option C; newest version of our Metal driver |
| `surya-ios27`, `surya-ios16` | Poco X3 NFC (Xiaomi, SM7150): iOS 27 port in progress, and iOS 16 | HakiOS terms / MIT | The iOS 27 port closest to our phone |
| `k6a` | Redmi Note 12 Pro 4G (SM7150), iOS 16 | MIT | Governor, RNDIS |
| `unixnu-nativemetal` | Metal for Adreno 7xx | BSD-2-Clause-Patent | Reference only (other GPU generation) |
| `aeryli-pixel3`, `perseus-ios27` | SDM845 phones: iOS 16.7, iOS 27.3 | MIT / none | Wi-Fi on the same radio (WCN3990) |
| `marnov-ios26`, `mapple-sweet`, `mapple-sm7150` | Preparation or build-only trees | none / MIT / MIT + APSL | Low |

Already here as remotes: `dc28088/main` (to 2026-11-27), `dana/main`, `dipa/main`. Not downloaded:
`marnov999/davinci-ios-gpu` (labelled private by its owner) and HakiOS `main` (211 MB; `sunfish-kernel` is its fork).

## 2. State elsewhere (claims) against ours

| Feature | DC28088, **our phone**, 16.7.16 | Pixel 4a, 16.7.16 | Pixel 4a, 27.3 | Ours, branch `gpu` |
| --- | --- | --- | --- | --- |
| Frame rate | about 37 | Settings 57, Home 53, Control Center 44 | about 49 on the home screen | `not-working`: 60 swaps/s offered, seconds with 0-1 shown (0197a) |
| UI drawing | no known visual bugs | icons fixed; Tips banner, thumbnails wrong | Liquid Glass | `partially-working`: icons, widgets, thumbnails missing |
| Wi-Fi | works; modem crash about 1 boot in 3 | works | works | `experimental`, rung 3 never recorded |
| Bluetooth audio, speaker, haptics | work | work (speaker quiet) | work | absent |
| Calls / SMS + data | calls / no | no | not tried / work | absent |
| Sleep and wake, sensors | work / stream only | work (auto-brightness parked) | work (no compass) | absent |
| Microphone, cameras | no | cameras partial | work (rough) | absent |
| Files "On My iPhone" | not stated for 16.7 | works | works on an APFS `/private/var` | missing |

DC28088 and kedybaykedy also run iOS 26.6.2 on our phone; Wi-Fi and cellular are blocked there.

**The hardware code for our phone is already in our repository.** All 230 iOS 16 kernel patches of `dc28088/main` are
in our branch `gpu-dana`, byte-identical (git blob comparison). `gpu` lacks its Bluetooth, audio, haptics, cellular and
sleep patches. `gpu-dana` booted on our phone and presented frames (d03, 2026-11-28; screen not seen by the user).

## 3. What we lack, ordered by what the user sees

"Confirmed" = read in our source or log. "Lead" = the effect on our phone is not tested.

| # | Visible fault | What we found on our side | Ready-made reference | Next proof |
| --- | --- | --- | --- | --- |
| 1 | Stutter | Confirmed: 0197a has seconds of 60 swaps / 0-1 presents, "60 waited for the GPU". `SwapWait` (selector 6) answers at once (`SweetFramebuffer.cpp:3242`). Lead: CoreAnimation then reuses a surface still being shown | DC28088 2011, 2023 (their claim: 30 -> 45-57 fps); Yofuness 0224 (`SwapWait` waits, 33 ms cap), 0274 (vsync phase), both MIT | Boot kernel 0184 (`sweetx=0x3f`, built, never booted) |
| 2 | Missing icons and wallpaper masks | See section 4: our patch 0183 probably turns "missing" into "sheared" | Yofuness 0251 (keep the client's row) | By eye on 0199m |
| 3 | Images that never appear | Confirmed: `newTextureViewWithPixelFormat:` returns nil without a log (`redwoodmetal.m:5095`). RenderBox, QuartzCore, SceneKit, VectorKit contain the selector. Lead: how often it is called | HakiOS `metal_driver.m:4079-4127` (APSL-2.0), `air_metal.c:2703` (MIT) | Log the call, then port |
| 4 | Hitches the first time something is drawn (expected, not measured here) | Confirmed: `-Dshader-cache=disabled` (`tools/metal-build.sh:79`); shaders compile again in every process | Recipe in `dc28088/main:NOTES.md` | Build flag + writable `MESA_SHADER_CACHE_DIR` |
| 5 | No "On My iPhone" in Files | Confirmed: `-[FPDVolume isEligibleForFPFS:]` and `resolveRoleForVolume:` exist in our build. Two independent projects (Yofuness on 16.7.16, the iOS 27 port) report that Files needs APFS or a patch; ours is HFS+. New: not among the hypotheses of `RESEARCH_FILES` | Yofuness `phone/tools/fpfix.m` (MIT) | Load it in `fileproviderd` only |
| 6 | 3D apps would draw wrongly (not tested here) | Confirmed empty in our driver: cull mode, winding, fill mode, depth bias, blend colour, visibility result | HakiOS `metal_driver.m` (APSL-2.0) does the first four; not blend colour or visibility | metaltest items first |
| 7 | No sound, vibration, Bluetooth, calls, sleep | Absent from `gpu`, present in `gpu-dana` (section 2) | `gpu-dana` | One piece at a time, haptics first |

Rows 1 and 7 decide how the phone feels. On the same GPU and iOS build Yofuness measures 57 fps in Settings
(p95 19.3 ms), so the hardware is not the limit. Their Metal stack is another one (metal2vulkan + Turnip), so this does
not show that ours gets there. Closer to ours: DC28088's driver has our donor and claims 45-57 fps on our phone model
(iOS 26, scripted scrolling) after fixing row 1. Rule R3 (replace the architecture) stays open until row 1 is measured.

Cheap switches worth one A/B each:
- `ca_vbl=1`: without it CoreAnimation never subscribes to our vsync. Our negative test (0122bc, 2026-11-06) used GL and
  the CPU copy; the pipeline is different now. Needs no build and fits the boot line (605 of 607 characters).
- `CA_DISABLE_LUMA_BOOST=1` in backboardd: Yofuness saves 2-3 ms per frame at low brightness. Needs a small patch.

## 4. New risk in our own batch 0199: row rounding may shear the icons

- Our xnu 0183 (`sweetgpu_share` bit 16, set in the 0199m image: `sweetgpu_share=31`) rounds surface rows to 64 bytes.
- Yofuness had the same rounding (0159) and traced garbled lock-screen, Control Center and Settings icons to it:
  CoreAnimation's archived images are copied with their original 32-byte rows and never read the new row back.
- Same surfaces in our logs: 75x144, 102x144, 105x144, 230x186, 360x246 and 312x202, all created with 6 keys, as in
  their list. Of our 13 logged surfaces with odd rows, 9 would be rounded and 4 would not fit and stay refused.
- Prediction for 0199m: diagonal, garbled icons where they are missing today, and log lines
  `rows A -> B (sweetgpu_share bit 16)`. If icons look right, this is refuted. Fallback without a build: `sweetgpu_share=15`.
- Probable real fix: keep the client's row and let the GPU read an aligned copy. The same copy covers the 8-byte (RGhA)
  surfaces of widgets and thumbnails that batch 0199 left out.

## 5. Checked and dropped

- `newHeapWithDescriptor:` returning nil as the cause of missing widgets: iOS 16.7's RenderBox does not use that selector.
- Real IOSurface use counts: Yofuness built them (0252) and the fault they were chasing stayed.
- Binding the compositor to a fast core: already on by default here (`sweetfb_bind`).

## 6. Risks

- **Licence.** DC28088, Dana and kedybaykedy publish no licence file. The MIT text in our repository is dipa-studio's and
  does not cover their own patches; the ledger row of 2026-11-28 said otherwise and is corrected. Our repository is
  public and already carries their patches on `origin/gpu-dana` (credited in its `CREDITS.md`). Prefer the licensed
  sources above, or ask those authors for an explicit licence before porting more of their code.
- **Root filesystem.** DC28088 had HFS+ damage on this phone model after forced resets of a running iOS, and then a boot
  that stopped before the home screen. Avoid such resets, and do not boot an unverified root: reflash first.
- The 0199m flash of 2026-12-06 did not finish. The root was flashed again on 2026-12-22 (payload 0199, 26 of 26 chunks).

## 7. Options

| | What | Gain | Cost and risk |
| --- | --- | --- | --- |
| **A (recommended)** | Stay on iOS 16.7.16 and `gpu`. Fix rows 1-6, then bring hardware from `gpu-dana` piece by piece | The visible faults have known fixes on this exact iOS build | Same tools, images and rollback as today |
| B | Move to DC28088/kedybaykedy's iOS 26.6.2 | Liquid Glass | Loses Wi-Fi and cellular; new firmware and root; no licence |
| C | Port the Pixel 4a's iOS 27.3 to our phone | The most complete system on this SoC | New partition (GPT change, erases `userdata`), a Linux PC with about 80 GB free, an iPhone 11 firmware, and new board file, panel, touch, amplifier and haptics drivers. No sweet port exists |

Why A before C: what C lacks for our phone (GT9896 touch, AW882xx amplifiers, AW8624 haptics) is what A brings up and
understands first. `surya-ios27`, also a Xiaomi with this SoC, is solving the boot part now (2026-12-22: kernel up, APFS on
UFS, blocked on a loader regression). Look at it again before starting C.
