#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Timelapse Render Daemon contributors
#
# Exit test for stage s1357 (task 1354): the impact map names non-v3 paths.
set -euo pipefail
cd "$(dirname "$0")/../.."
python3 -I - <<'PY'
import re, tomllib
cfg = tomllib.load(open(".mason/mason.toml", "rb"))["impact"]
for key in ("docs/**", "scripts/**", "rewrite/**", "README.md"):
    assert key in cfg, key
for key, suites in cfg.items():
    if "ffmpeg-smoke" in suites:
        assert key == "v3/ffmpeg/**", key
    if not key.startswith(("v3/", ".github", ".mason")):
        assert suites == [], key
spec = open("v3/1-trd-core-daemon.md").read()
m = re.search(r"```toml\n(\[impact\]\n.*?)```", spec, re.S)
assert m, "spec block"
assert tomllib.loads(m.group(1))["impact"] == cfg, "spec differs"
print("ok")
PY
bash v3/scripts/suite.sh t0-diff-check
