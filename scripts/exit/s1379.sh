#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Timelapse Render Daemon contributors
#
# Exit test for stage s1379 (task 1366): the ffmpeg dependency cache.
set -euo pipefail
cd "$(dirname "$0")/../.."
bash v3/scripts/test-scripts.sh
bash v3/scripts/check-spdx.sh
grep -q TRD_FFMPEG_CACHE v3/ffmpeg/README.md
