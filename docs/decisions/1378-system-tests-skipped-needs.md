# Decision: `skipped` is ambiguous in system-test job conditions

`needs.<job>.result == 'skipped'` means both "build was off" and "an upstream job failed".
Accepting it hid failed builds behind a missing-artifact error in the test jobs. The test jobs
now accept a skipped package job only when `needs.version.outputs.build == 'false'`; otherwise
they need `success`. A failed build is reported at its own job.
