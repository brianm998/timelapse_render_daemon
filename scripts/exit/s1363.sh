#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Timelapse Render Daemon contributors
#
# Exit test for stage s1363 (task 1356): the trd gate bounds hung tests and jobs.
set -euo pipefail
cd "$(dirname "$0")/../.."
bash v3/scripts/check-spdx.sh
bash v3/scripts/check-workflows.sh
(cd v3/trd && cargo test -p trd-core --test engine --locked world_drop_releases_held_render_on_panic)
# A deliberately hung test, in a crate outside the worktree, fails with its name and TIMEOUT.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/hang/src" "$tmp/hang/.config"
printf '[package]\nname = "hang"\nversion = "0.0.0"\nedition = "2021"\n' > "$tmp/hang/Cargo.toml"
printf '#[test]\nfn deliberately_hung_test() { std::thread::sleep(std::time::Duration::from_secs(600)); }\n' > "$tmp/hang/src/lib.rs"
printf '[profile.default]\nslow-timeout = { period = "1s", terminate-after = 2 }\n' > "$tmp/hang/.config/nextest.toml"
out="$tmp/out.txt"
if (cd "$tmp/hang" && cargo nextest run) > "$out" 2>&1; then
  echo "the hung test passed" >&2; exit 1
fi
grep -q 'deliberately_hung_test' "$out" && grep -q 'TIMEOUT' "$out"
echo "ok"
