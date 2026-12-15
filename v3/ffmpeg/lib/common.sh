#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Timelapse Render Daemon contributors
#
# Shared helpers for v3/ffmpeg/build.sh.  Sourced, never run directly.
#
# Written for bash 3.2, which is what macOS ships as /bin/bash: no associative arrays, no
# mapfile, and an empty array must be expanded as ${arr[@]+"${arr[@]}"} under `set -u`.
#

log()  { printf '==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# need_cmd <command> <how to get it>
need_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "'$1' not found in PATH. $2"
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

sha256_stdin() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum | cut -d' ' -f1
    else
        shasum -a 256 | cut -d' ' -f1
    fi
}

detect_host() {
    case "$(uname -s)" in
        Darwin)               HOST_OS=macos ;;
        Linux)                HOST_OS=linux ;;
        MINGW*|MSYS*|CYGWIN*) HOST_OS=windows ;;
        *) die "unsupported host OS: $(uname -s)" ;;
    esac
    case "$(uname -m)" in
        arm64|aarch64)  HOST_ARCH=arm64 ;;
        x86_64|amd64)   HOST_ARCH=x64 ;;
        *) die "unsupported host architecture: $(uname -m)" ;;
    esac
}

cpu_count() {
    getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4
}

# fetch_tarball <name> <url> <sha256>
# Downloads (once), verifies, and unpacks into $SRC_DIR/<name> with the top-level directory
# stripped.  A checksum mismatch is fatal: the pins in versions.env are the whole point.
fetch_tarball() {
    local name=$1 url=$2 sha=$3
    local dir="$SRC_DIR/$name" file="$SRC_DIR/${url##*/}"
    [ -f "$dir/.fetched-$sha" ] && return 0

    if [ ! -f "$file" ] || [ "$(sha256_of "$file")" != "$sha" ]; then
        log "downloading $url"
        curl -fL --retry 5 --retry-all-errors --retry-delay 5 -o "$file.part" "$url"
        mv "$file.part" "$file"
    fi
    local got
    got=$(sha256_of "$file")
    [ "$got" = "$sha" ] || die "checksum mismatch for ${file##*/}
       expected $sha
       got      $got
       (if the upstream archive was legitimately re-issued, update versions.env)"

    rm -rf "$dir"
    mkdir -p "$dir"
    tar -xf "$file" -C "$dir" --strip-components=1
    touch "$dir/.fetched-$sha"
}

# fetch_git <name> <url> <commit>
# A shallow fetch of exactly one commit into $SRC_DIR/<name>.
fetch_git() {
    local name=$1 url=$2 commit=$3
    local dir="$SRC_DIR/$name"
    if [ -d "$dir/.git" ] && [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" = "$commit" ]; then
        return 0
    fi
    log "fetching $name $commit from $url"
    rm -rf "$dir"
    mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch -q --depth 1 origin "$commit"
    git -C "$dir" checkout -q --detach FETCH_HEAD
    [ "$(git -C "$dir" rev-parse HEAD)" = "$commit" ] || die "$name: fetched commit is not $commit"
}

# fetch_git_sparse <name> <url> <commit> <path>...
# Like fetch_git, but checks out only the given paths and fetches no other file contents, for
# repositories (AMF) where the part wanted is a few hundred KB of a very large tree.
fetch_git_sparse() {
    local name=$1 url=$2 commit=$3
    shift 3
    local dir="$SRC_DIR/$name"
    if [ -d "$dir/.git" ] && [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" = "$commit" ] \
       && [ -f "$dir/.sparse-$(printf '%s' "$*" | tr -c 'A-Za-z0-9' _)" ]; then
        return 0
    fi
    log "fetching $name $commit from $url (only: $*)"
    rm -rf "$dir"
    mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url"
    git -C "$dir" sparse-checkout init --no-cone
    git -C "$dir" sparse-checkout set "$@"
    git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$commit"
    git -C "$dir" checkout -q --detach FETCH_HEAD
    [ "$(git -C "$dir" rev-parse HEAD)" = "$commit" ] || die "$name: fetched commit is not $commit"
    touch "$dir/.sparse-$(printf '%s' "$*" | tr -c 'A-Za-z0-9' _)"
}

# ── dependency cache ─────────────────────────────────────────────────────────
# A step listed in $CACHE_STEPS has the files it installs into $PREFIX saved to a cache outside
# the worktree, keyed by the step's run_step key, so a fresh worktree restores it instead of
# rebuilding (x265's NASM objects alone take minutes each).  TRD_FFMPEG_CACHE=off disables it.
# A cache problem is only ever a warning: the step then builds normally.
CACHE_STEPS=" x264 x265 dav1d svtav1 libvpx ffmpeg "

# cache_dir: prints <cache root>/<target>, or nothing when the cache is off.
cache_dir() {
    local root="${TRD_FFMPEG_CACHE:-${XDG_CACHE_HOME:-${HOME:-}/.cache}/trd-ffmpeg}"
    [ "$root" = off ] && return 0
    [ -n "${HOME:-}${TRD_FFMPEG_CACHE:-}${XDG_CACHE_HOME:-}" ] || return 0
    printf '%s/%s\n' "$root" "$TARGET"
}

cache_wants() {
    [ -n "$(cache_dir)" ] && case "$CACHE_STEPS" in *" $1 "*) return 0 ;; esac
    return 1
}

# sed replacement text for a literal string
sed_escape() { printf '%s' "$1" | sed 's/[\\&|]/\\&/g'; }

# cache_rewrite <dir> <from> <to>: replaces <from> by <to> in the text files under <dir>.
cache_rewrite() {
    local dir=$1 from to f
    from=$(printf '%s' "$2" | sed 's/[][\\.*^$|]/\\&/g')
    to=$(sed_escape "$3")
    find "$dir" -type f \( -name '*.pc' -o -name '*.cmake' -o -name '*.la' -o -name '*.h' -o -path '*/.trd-extra/*' \) | while IFS= read -r f; do
        if grep -q -F -- "$2" "$f" 2>/dev/null; then
            sed -i.trdbak "s|$from|$to|g" "$f" && rm -f "$f.trdbak"
        fi
    done
}

# cache_snapshot <file>: lists the files and links in the cached prefix (not .stamps), sorted.
# The cached prefix is $CACHE_PREFIX, default $PREFIX (the ffmpeg step installs into its own).
cache_snapshot() {
    local root="${CACHE_PREFIX:-$PREFIX}"
    if [ ! -d "$root" ]; then : > "$1"; return 0; fi
    ( cd "$root" && find . -path ./.stamps -prune -o \( -type f -o -type l \) -print | LC_ALL=C sort ) > "$1"
}

# CACHE_EXTRA: absolute paths of files outside the prefix that a step also saves and restores to
# the same place (the ffmpeg step's config.h and COPYING, which package_target reads).
# They are kept in the entry under .trd-extra/<position in the list>, so the build directory may differ.

# cache_save <name> <key> <before-snapshot>
cache_save() {
    local name=$1 key=$2 before=$3 dir stage list tmp root="${CACHE_PREFIX:-$PREFIX}" f n
    dir=$(cache_dir)
    [ -n "$dir" ] || return 0
    stage=$(mktemp -d "${TMPDIR:-/tmp}/trd-cache-stage.XXXXXX") || return 1
    list="$stage.list"
    cache_snapshot "$stage.after" && LC_ALL=C comm -13 "$before" "$stage.after" > "$list"
    if [ ! -s "$list" ]; then rm -rf "$stage" "$stage.after" "$list"; return 0; fi
    mkdir -p "$dir" || { rm -rf "$stage" "$stage.after" "$list"; return 1; }
    tmp="$dir/.$name-$key.$$.tmp"
    if ! tar -C "$root" -cf - -T "$list" | tar -C "$stage" -xf -; then
        rm -rf "$stage" "$stage.after" "$list" "$tmp"
        return 1
    fi
    n=0
    for f in ${CACHE_EXTRA:-}; do
        n=$((n + 1))
        [ -f "$f" ] || continue
        mkdir -p "$stage/.trd-extra" && cp "$f" "$stage/.trd-extra/$n" \
            || { rm -rf "$stage" "$stage.after" "$list" "$tmp"; return 1; }
    done
    if cache_rewrite "$stage" "$root" @TRD_PREFIX@ \
       && tar -C "$stage" -cf "$tmp" . \
       && mv -f "$tmp" "$dir/$name-$key.tar"; then
        rm -rf "$stage" "$stage.after" "$list"
        return 0
    fi
    rm -rf "$stage" "$stage.after" "$list" "$tmp"
    return 1
}

# cache_restore <name> <key>: 0 when the step's files were restored into the cached prefix.
cache_restore() {
    local name=$1 key=$2 dir file stage root="${CACHE_PREFIX:-$PREFIX}" f
    dir=$(cache_dir)
    [ -n "$dir" ] || return 1
    file="$dir/$name-$key.tar"
    [ -f "$file" ] || return 1
    stage=$(mktemp -d "${TMPDIR:-/tmp}/trd-cache-stage.XXXXXX") || return 1
    if tar -C "$stage" -xf "$file" 2>/dev/null \
       && cache_rewrite "$stage" @TRD_PREFIX@ "$root" \
       && mkdir -p "$root" \
       && cache_restore_extra "$stage" \
       && tar -C "$stage" -cf - . | tar -C "$root" -xf -; then
        rm -rf "$stage"
        return 0
    fi
    rm -rf "$stage"
    warn "$name: cache entry $file is unusable; building"
    return 1
}

# cache_restore_extra <stage>: moves the saved extra files to their places, out of the stage.
cache_restore_extra() {
    local stage=$1 f n=0
    [ -d "$stage/.trd-extra" ] || return 0
    for f in ${CACHE_EXTRA:-}; do
        n=$((n + 1))
        [ -f "$stage/.trd-extra/$n" ] || continue
        mkdir -p "$(dirname "$f")" && cp "$stage/.trd-extra/$n" "$f" || return 1
    done
    rm -rf "$stage/.trd-extra"
}

# run_step <name> <function> [extra stamp input...]
#
# Runs <function> in a subshell with `set -e`, logging to $LOG_DIR, unless the step's stamp in
# $PREFIX/.stamps says it already ran with identical inputs.  The stamp hashes the function's
# own text and the toolchain description, so editing a recipe (or switching target) re-runs
# exactly that step; the extra arguments let a step depend on things that are not in its text
# (a pinned version, the stamps of the steps it consumes).
run_step() {
    local name=$1 fn=$2
    shift 2
    local key stamp="$PREFIX/.stamps/$name" log_file="$LOG_DIR/$TARGET-$name.log"
    key=$( { declare -f "$fn"; printf '%s\n' "$T_ENV_KEY"; [ "$#" -gt 0 ] && printf '%s\n' "$@"; } | sha256_stdin )

    if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$key" ]; then
        log "$name: up to date"
        return 0
    fi

    mkdir -p "$LOG_DIR" "$PREFIX/.stamps"
    local cached=0 before=""
    if cache_wants "$name"; then
        cached=1
        if cache_restore "$name" "$key"; then
            log "$name: restored from cache"
            printf '%s\n' "$key" > "$stamp"
            return 0
        fi
        before="$LOG_DIR/.$TARGET-$name.before"
        cache_snapshot "$before" || cached=0
    fi

    log "$name: building (log: $log_file)"
    local rc
    set +e
    if [ -n "${FFMPEG_BUILD_VERBOSE:-}" ]; then
        ( set -e; "$fn" ) 2>&1 | tee "$log_file"
        rc=${PIPESTATUS[0]}
    else
        ( set -e; "$fn" ) >"$log_file" 2>&1
        rc=$?
    fi
    set -e
    if [ "$rc" -ne 0 ]; then
        [ -n "${FFMPEG_BUILD_VERBOSE:-}" ] || { echo "---- last 60 lines of $log_file ----" >&2; tail -n 60 "$log_file" >&2; }
        die "$name failed (exit $rc); full log: $log_file"
    fi
    if [ "$cached" = 1 ]; then
        cache_save "$name" "$key" "$before" || warn "$name: could not save to the cache"
        rm -f "$before"
    fi
    printf '%s\n' "$key" > "$stamp"
}

# stamps_digest <step>...: one hash over the named steps' stamps, for the step that consumes
# them.  Named rather than "everything", so a step that FFmpeg does not use (headers a step adds
# for some other consumer) cannot make the shipping build look out of date.
stamps_digest() {
    local step
    for step in "$@"; do
        cat "$PREFIX/.stamps/$step" 2>/dev/null || echo "missing:$step"
    done | sha256_stdin
}
