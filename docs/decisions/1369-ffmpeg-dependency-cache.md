# 1369: ffmpeg dependency cache

ffmpeg-smoke built every library from scratch in each worktree, and x265 with NASM 3.02 took more
than 5 minutes per assembly file, so the suite timed out.

Decision: a persistent cache outside the worktree, per dependency step, keyed by the step's
existing run_step key plus the NASM version. Paths in `.pc/.cmake/.la/.h` files are rewritten to
a placeholder when saving and back to the new prefix when restoring. Entries are written to a
temporary name and moved into place. FFmpeg itself is not cached (it builds quickly from restored
prefixes). Cache trouble only warns. NASM was not pinned: no faster version has been verified.
The first build on a machine is still slow; the README says to warm the cache once.
