# Upstream survey 2026-12-27: fixes for video (A), microphone hang (B), grey Save (C)

Baseline: `UPSTREAM_SURVEY-2026-12-22.md`. Method: `gh` read-only API, web search, `git show` on fetched refs, `rg` on our tree.
Source read only. Nothing was built, run, booted or downloaded as a binary. "Works" about another project is its author's claim.

## Short answer
- **A has a likely ready fix that was already in our remotes**: `dc28088/main` xnu 0207. Not in `gpu`.
- **C has a likely new fix** from a repository we did not track (Sony Xperia port, 2026-12-26/27).
- **B: nothing found** that addresses it.
- The three tracked upstreams have not moved: dipa `45263be`, DC28088 `a669078` (+ `codex/gpu-ui-0249` `9d16cc8`), Dana `fa8c53a`. No rename among the three.

## Adopt list, most useful first

| # | Item | Link, commit, date | What it does | Bug | Do we have it (how checked) | Licence | Author's evidence | Effort |
|---|---|---|---|---|---|---|---|---|
| 1 | xnu 0207 display plane alignment as a dictionary | [DC28088/ios-sweet](https://github.com/DC28088/ios-sweet) `3755735`, 2026-11-06, `xnu/patches/0207-sweet-display-plane-alignment-dict.patch`; also in `gpu-dana` | `DisplayPipePlaneBaseAlignment` = `{PlaneBaseAlignmentLinear=64}` instead of the number 64 | A | **No.** `git grep PlaneBaseAlignmentLinear gpu` empty; `gpu` still publishes `64ULL, 32` (0046, 0061; context in 0086, 0095) | none in that repo (~15 lines in an XNU file) | Real device, our phone model: mediaserverd log showed `-[__NSCFNumber objectForKey:]` in VideoToolbox; later notes say Safari video plays | Very small: one kernel patch, one CI build |
| 2 | xnu 0211 IOSurface plane row stride | same commit, `0211-sweet-iosurface-plane-row-abi.patch`; also in `gpu-dana` | writes a plane's bytesPerRow at record offset `0x10`; `0x08` is reserved, so the row getter returned 0 | A (second stage) | **No.** Only `put32(p, 0x08, pl->bytesPerRow)` in 0046:704; no later patch changes it | as above | Real device: after 0207 the software H.264 decoder died with SIGBUS; 0211 was the row-stride candidate. Their 2026-11-06 README says video plays. That 0211 alone cured the SIGBUS is not stated | Very small; take with 1 |
| 3 | HFS answers for APFS-only file questions (`fsctl` group 'J') | [VictorX6996/ios-poplar](https://github.com/VictorX6996/ios-poplar) `de237d255`, 2026-12-27, `xnu/patches/0093-poplar-userland.patch` (`sweet_apfs_answer`) | where HFS returns ENOTTY, answers "not in a sync root", "not purgeable" etc. Without it "a file that gives an error is not there": nothing in Files, no Downloads folder | C | **No.** `rg 'fsctl\|statfs\|var_apfs' xnu/patches` empty. We have only `userland/fpfix` | MIT (repo); patches XNU (APSL) | Real device (XZ1, iOS 16.7.16, HFS root), commit message and code comments | Small: ~40 lines in `vfs_syscalls.c`, behind a boot-arg |
| 4 | Root volume reads as "apfs" to `fileproviderd` only | same repo `e0e3e1c88`, 2026-12-26 (idea credited to HakiOS `var_apfs`) | kernel equivalent of the first half of our `fpfix` | C (fallback) | **Equivalent present**: `userland/fpfix/fpfix.m` overrides `isEligibleForFPFS:`; "On My iPhone" is listed | as 3 | Real device | Skip unless fpfix proves incomplete |
| 5 | Downloads service and exception reporter | same repo `563d83c7b` (2026-12-26), `de237d255`; `userland/gpu/poplar_downloads.m` | logs every NSException with backtrace; lets Safari downloads land in On My iPhone | C / downloads | No (not in our tree) | MIT | Real device | Only if downloads still fail after 3 |
| 6 | `VirtualAudio` needed for video with sound | [xNekom/ios-mondrian](https://github.com/xNekom/ios-mondrian) `dd681bbc4`, `cb28d4ebe`, 2026-12-18 | with `VirtualAudio.plugin` parked in `HAL.disabled`, mediaserverd segfaults (`AQTapIONode`) on video with audio | A (possible third stage) | **Partly**: xnu 0187 moves it in (`tools/root-hardware.py:59`). I did not check which boot-args of our current image do so | none declared | Real device (SM8475, iOS 16) | Check only: keep the speaker bit on for the video test |
| 7 | YCbCr / planar IOSurface in the Metal driver | DC28088 `9d16cc8` (2026-11-12) and later `a72adb7`, `e51ee49`, `ac6a662` | `9d16cc8`: NV12 planes as R8/RG8 textures, format 500 converted to RGBA on the CPU, 64-byte pitch rules; kernel untouched | A (if an app samples video through our Metal) | **Not equivalent**: it patches `userspace/native-metal`, which `gpu` does not have; `rg` over `userland/metal` patches finds no planar/420 handling. Donor source outside the repo not checked | none | Real device; kept Safari video working through a GPU update | Large (port, not cherry-pick). Wait for the post-0207 result |
| 8 | Microphone capture on our phone model | [kedybaykedy-bit/Honeycrisp](https://github.com/kedybaykedy-bit/Honeycrisp) `550a324`, 2026-12-26, xnu 2043, `userspace/audio/sweet_{audio_plugin_hpmic,swr_mic}.c` | CoreAudio input device from the headphone mic path (WCD9375 SoundWire) | B (indirect) | No (mic not ported) | none | Claim: "verified in Voice Memos", iOS 26.6.2 | Large; not a fix for the hang as far as shown |
| 9 | Synthetic camera source in the capture daemon | [Lakr233/vphone-cli](https://github.com/Lakr233/vphone-cli) `VPhoneGuestComponents/VCamCaptured/libvcamcaptured.m` | hooks the server side of `FigCaptureSourceRemoteCopyCaptureSources` and supplies a source list | B (reference only) | No | MIT | Virtual machine, iOS 26 (`cameracaptured`); not iOS 16, not a no-mic fix | Reading only |

## Why item 1 is very probably bug A
- Verified by me: our published value is the bare number; our log has `mediaserverd` + "uncaught exception of type NSException"
  (`logs/xnu-0201a-2.txt`, first at line 8303), the same symptom DC28088 traced on 2026-11-05.
- Author's claim: the reason was `objectForKey:` sent to an NSNumber, from `FPSupport_ShouldApplyVideoTrackMatrix`.
- Inference: ours is the same exception. Not proven, we never printed the reason. The flashed `excprobe` (0201a-3) tests this:
  an `EXC` line naming `__NSCFNumber objectForKey:` confirms it. Our Metal driver need not be involved.
- DC28088 also saw a `backboardd` SIGSEGV reading IOSurface EDR metadata; source not established by them.

## B: what was and was not found
- No commit message or note in poplar, mondrian, plj110, Honeycrisp or DC28088 matched FigCapture, capture source or a
  microphone hang (keyword filter over recent commits and DC28088 `NOTES.md`; not a code audit).
- GitHub code search for `FigCaptureSourceRemoteCopyCaptureSources`: only vphone-cli and symbol-diff dumps.
- Inference: mediaserverd dies or stalls for another reason (A) and leaves SpringBoard's synchronous call waiting.
  Re-test B after items 1-2; do not assume it is fixed.

## Other new things, not about A-C
- poplar `563d83c7b`: share sheets waited forever because `sharingd` waited for a `bluetoothd` that never answers. Relevant
  only in a `sweethw` mask without Bluetooth.
- lucalab03-cpu (MediaTek): AIR->NIR disk cache (2026-12-18). We have our own shader cache (0042).
- oulol/ios-angelican: MediaTek Bluetooth (2026-12-26/27). Not our radio.
- tosasitill/ios_plj110 (MT6993): camera, mic HAL, NativeMetal. Different hardware.

## Places checked with nothing new for us
- dipa-studio: `main` unchanged; PRs since baseline are a Tucana port; issues unrelated (S24 FE, hashes); no releases.
- DC28088 branches and forks, Dana branches/forks/discussions (0): nothing newer than the fetched heads, apart from Honeycrisp.
- `Yofuness/ios-sunfish`: last push 2026-11-14 (before baseline). `linkvision-shop/ios-sunfish`: 12-21, last commits are UFS capture from 12-06.
- `riniki5` (to 11-29), `frokfrdk` (keyword hits only up to 10-24), `zenkernelsam` (modem/power), `rktdnt`, `Lop1874`, `CodyCoding27`, `vvirei333`.
- Web search (video/mediaserverd on emulated or ported iOS): only vphone-cli PR 1184 (closed, unmerged; VM hardware decode).

## Not checked
- dipa has about 1248 forks: I read the 100 most recently pushed, filtered to those with more history than upstream. Private
  forks, and many tiny CI-only forks, are not covered.
- HakiOS family repositories (many, several pushed today), `akshaynexus/iOSOnAnd` tracker data, Inferno, Reddit/Discord/Telegram.
- Commit filtering was by keyword on recent pages only; a relevant fix under an unrelated message would be missed.
- poplar hardware video (Venus, 2026-12-27) is for a different SoC generation and was not studied.

## Licence note
DC28088, Dana and Honeycrisp publish no licence. Items 1-2 are a few lines of interface facts (property shape, field offset):
reimplement with credit, or ask. poplar is MIT. Record source and commit in `RESEARCH_LEDGER.md` before importing.
