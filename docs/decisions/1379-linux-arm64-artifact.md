# 1379: Linux arm64 install job and the missing artifact

Run 46205258145 failed in `Linux install (ubuntu-24.04-arm)` with "Artifact not found for name:
release-asset-trd-linux-arm64". The upload name in `v3-trd-build.yml`
(`release-asset-trd-${{ matrix.target }}`, target `linux-arm64`) and the download name in
`v3-system-tests.yml` agree, so the names are not the cause. The run logs were not available to
this change, so the root cause is not confirmed: the likely cause is that the arm64 build job in
`trd packages` did not upload (it failed or was skipped) while the test job still started, because its
`if:` accepted a skipped `trd-packages` even when this run builds.

Decision: the job now starts only when `trd-packages` succeeded, or was skipped because the run
was told not to build. A step before the download lists the run's artifacts and fails with an
error naming the missing artifact and the build job to read. The next red run will then show the
real cause directly.
