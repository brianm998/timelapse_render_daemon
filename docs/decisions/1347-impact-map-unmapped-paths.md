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

Also fixed here, because this task's own test rounds hit it: `trd-test` hung in
`switch_scans_the_new_folders` (task 1330). S1 and Qb are complete, so the engine started EXIF
collections on `spawn_blocking` threads; the test's stand-in exiftool waited for `release-exif`,
which the test never wrote, and the tokio runtime waits for blocking threads when it drops. The
test now writes the release, and the stand-in gives up once the fixture directory is gone or after
the hang guard, so a held collection can no longer outlive any test.
