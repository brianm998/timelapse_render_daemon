# 1383: the macOS install job names a missing artifact

The macOS install job failed with "Artifact not found for name: release-asset-trd-macos-universal".
The Linux job already checks the run's artifact list first (8f80d2e); the macOS job now does the
same, with `actions: read` permission, and fails naming the 'trd packages / macOS universal' build
job. The job is still gated on `build == 'false'` or a successful `trd-packages`.
