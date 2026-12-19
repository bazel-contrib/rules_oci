#!/usr/bin/env bash
# Runs image.sh in copy mode with a coreutils wrapper whose `cp` keeps a read-only
# blob read-only, as cp does on Windows. Copying a layer a second time then fails,
# and so does regctl when it replaces a blob of the base.
set -o pipefail -o errexit -o nounset

readonly TEMPLATE="$1"
readonly JQ="$PWD/${2/external\//../}"
readonly COREUTILS="$PWD/${3/external\//../}"
readonly REGCTL="$PWD/${4/external\//../}"
readonly BASE="$5"
readonly LAYER="$6"

# This relies on Bazel outputs being read-only and the test not running as root:
# with writable outputs the copy stays writable, and root can write to a
# read-only file anyway, so the test would pass even without the fix.
readonly SHIM_DIR="$TEST_TMPDIR/shim"
mkdir -p "$SHIM_DIR"
# image.sh replaces PATH, so the wrapper only uses sh builtins and coreutils.
cat >"$SHIM_DIR/coreutils" <<SHIM
#!/bin/sh
set -e
"$COREUTILS" "\$@"
if [ "\$1" = cp ]; then
    src=""
    dest=""
    for arg in "\$@"; do
        src="\$dest"
        dest="\$arg"
    done
    case "\$dest" in
    */blobs/*) [ -w "\$src" ] || "$COREUTILS" chmod a-w "\$dest" ;;
    esac
fi
SHIM
chmod +x "$SHIM_DIR/coreutils"

function build() {
    local output="$1" script="$TEST_TMPDIR/image.sh"
    shift
    sed \
        -e "s#{{jq_path}}#$(dirname "$JQ")#" \
        -e "s#{{regctl_path}}#$(dirname "$REGCTL")#" \
        -e "s#{{coreutils_path}}#$SHIM_DIR#" \
        -e "s#{{output}}#$output#" \
        -e "s#{{treeartifact_symlinks}}#0#" \
        "$TEMPLATE" >"$script"
    chmod +x "$script"
    "$script" "$@"
}

function manifest() {
    "$JQ" . "$1/blobs/$("$JQ" -r '.manifests[0].digest | sub(":"; "/")' "$1/index.json")"
}

# Linux and macOS can replace a read-only file, so check that the blobs are writable.
readonly UNCHANGED="$TEST_TMPDIR/unchanged"
build "$UNCHANGED" "--from=$BASE"
read_only="$(find "$UNCHANGED/blobs" -type f ! -perm -u+w)"
if [[ -n "$read_only" ]]; then
    echo "regctl cannot replace these blobs on Windows:" >&2
    echo "$read_only" >&2
    exit 1
fi

digest="$(manifest "$BASE" | "$JQ" -r '.layers[0].digest')"
readonly DESCRIPTOR="$TEST_TMPDIR/descriptor.json"
"$JQ" -n --arg digest "$digest" --argjson size "$("$COREUTILS" stat -L -c %s "$LAYER")" \
    '{digest: $digest, diffid: $digest, size: $size, compression: "", history: {created_by: "test"}}' >"$DESCRIPTOR"

readonly REPEATED="$TEST_TMPDIR/repeated"
build "$REPEATED" "--from=$BASE" "--layer=$LAYER=$DESCRIPTOR" "--layer=$LAYER=$DESCRIPTOR"
count="$(manifest "$REPEATED" | "$JQ" --arg digest "$digest" '[.layers[] | select(.digest == $digest)] | length')"
if [[ "$count" != 3 ]]; then
    echo "expected the layer three times in the manifest, got $count" >&2
    exit 1
fi
