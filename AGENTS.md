# Working on ios-sweet

- Read `CLAUDE.md` first, then `docs/agent-progress/PROJECT_STATE.md` and
  `docs/agent-progress/NEXT_PROMPT.md` (the next concrete action). `NOTES.md` is the
  older running log (entries end 2026-11-21): project goal, hardware facts,
  artifact locations.
- The user switches agents frequently. After each milestone and before stopping,
  update `docs/agent-progress/` (`TEST_LOG.md`, `PROJECT_STATE.md`,
  `NEXT_PROMPT.md`). Record commits, CI run IDs, exact build/boot results and
  unfinished work. Distinguish observations from guesses.
- Commit completed changes. Use `gh` for GitHub Actions kernel builds and logs.
  Local single-file cross-compiles are useful before spending a CI run.
- Device bring-up uses temporary `fastboot boot` images. Preserve the Android
  installation and partition backups. The user approved (2026-10-15) using
  internal UFS for iOS and said Android may be deleted: the iOS root goes
  into the existing `userdata` partition (no GPT changes). Keep bootloaders,
  recovery, modem, persist and the backups intact, and confirm each
  destructive step with the user before running it. The only standing
  exception is the one written in `CLAUDE.md` under Safety.
- Keep device dumps, serial numbers and downloaded Apple artifacts out of git.
