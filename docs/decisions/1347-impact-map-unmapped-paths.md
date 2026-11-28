# Decision 1347: name the non-v3 paths in the impact map

Problem: task 1350 changed only `v3/trd` plus notes under `docs/`, yet `ffmpeg-smoke` ran and
timed out on a cold from-source build of x264, x265, dav1d, svtav1, libvpx and ffmpeg.

Cause: "a path no line names runs everything". `docs/` (and root files, `scripts/`, `rewrite/`,
the Perl daemon) had no `[impact]` line, so every suite ran.

Decision: name those paths in `[impact]` with an empty suite list, like `CLAUDE.md`. Only
`v3/ffmpeg/**` lists `ffmpeg-smoke`. The block in `v3/1-trd-core-daemon.md` §11.3 is identical.

Not taken: raising `test_timeout_s` (the registration file is owner-only and not committed, and
the build would still be wasted work); a shared prebuilt dependency cache across worktrees
(larger, separate task).

Reopen if `ffmpeg-smoke` still times out for a change under `v3/ffmpeg/`.
