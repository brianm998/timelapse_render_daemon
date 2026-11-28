# 1353: trd gate hang guard

A hung trd test held a landing for hours because the job timeout was 360 minutes.

Decision: job timeouts of about twice the green time, and cargo-nextest for the test run with
`slow-timeout = { period = "60s", terminate-after = 2 }`. A libtest wrapper was rejected: libtest
only prints "running for over 60 seconds" and never fails the test. nextest skips doctests, so
`ci.sh` runs `cargo test --doc` afterwards; coverage uses `cargo llvm-cov nextest` (doctests are
not part of the floors). The engine test `World` releases its held render on Drop, so a failed
assertion cannot leave a fake ffmpeg running. The queue.rs fixture already releases through its
`drain` helper and was left alone.
