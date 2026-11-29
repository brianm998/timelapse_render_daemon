#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Timelapse Render Daemon contributors
#
# Exit test for stage s1394 (task 1401): ffmpeg build-tree directories.
set -euo pipefail
cd "$(dirname "$0")/../.."
bash v3/scripts/test-scripts.sh
bash v3/scripts/check-spdx.sh
grep -q ffmpeg_prepare_build_dirs v3/ffmpeg/lib/deps.sh
