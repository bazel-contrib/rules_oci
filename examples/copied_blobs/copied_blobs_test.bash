#!/usr/bin/env bash
# Runs image.sh in copy mode with a coreutils wrapper whose `cp` keeps a read-only
# layer read-only, as cp does on Windows, so copying a layer a second time fails.
# The wrapper rejects a config or manifest: regctl cannot replace a read-only one on
# Windows, but on Linux and macOS it can, which would hide the problem.
set -o pipefail -o errexit -o nounset

readonly TEMPLATE="$1"
readonly JQ="$PWD/${2/external\//../}"
readonly COREUTILS="$PWD/${3/external\//../}"
readonly REGCTL="$PWD/${4/external\//../}"
readonly BASE="$5"
readonly LAYER="$6"

function jq() {
    "$JQ" "$@"
}

function manifest() {
    jq . "$1/blobs/$(jq -r '.manifests[0].digest | sub(":"; "/")' "$1/index.json")"
}

digest="$(manifest "$BASE" | jq -r '.layers[0].digest')"

# The check of the repeated layer relies on Bazel outputs being read-only and the
# test not running as root, who can write to a read-only file.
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
    */blobs/*/${digest#*:}) [ -w "\$src" ] || "$COREUTILS" chmod a-w "\$dest" ;;
    */blobs/*)
        echo "regctl cannot replace this copy on Windows: \$dest" >&2
        exit 1
        ;;
    esac
fi
SHIM
chmod +x "$SHIM_DIR/coreutils"

readonly OUTPUT="$TEST_TMPDIR/image"
readonly SCRIPT="$TEST_TMPDIR/image.sh"
sed \
    -e "s#{{jq_path}}#$(dirname "$JQ")#" \
    -e "s#{{regctl_path}}#$(dirname "$REGCTL")#" \
    -e "s#{{coreutils_path}}#$SHIM_DIR#" \
    -e "s#{{output}}#$OUTPUT#" \
    -e "s#{{treeartifact_symlinks}}#0#" \
    "$TEMPLATE" >"$SCRIPT"
chmod +x "$SCRIPT"

readonly DESCRIPTOR="$TEST_TMPDIR/descriptor.json"
jq -n --arg digest "$digest" --argjson size "$("$COREUTILS" stat -L -c %s "$LAYER")" \
    '{digest: $digest, diffid: $digest, size: $size, compression: "", history: {created_by: "test"}}' >"$DESCRIPTOR"

"$SCRIPT" "--from=$BASE" "--layer=$LAYER=$DESCRIPTOR" "--layer=$LAYER=$DESCRIPTOR"
count="$(manifest "$OUTPUT" | jq --arg digest "$digest" '[.layers[] | select(.digest == $digest)] | length')"
if [[ "$count" != 3 ]]; then
    echo "expected the layer three times in the manifest, got $count" >&2
    exit 1
fi
