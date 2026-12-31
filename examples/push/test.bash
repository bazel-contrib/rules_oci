#!/usr/bin/env bash
set -o pipefail -o errexit -o nounset

readonly CRANE="${1/external\//../}"
readonly PUSH_IMAGE="$2"
readonly PUSH_IMAGE_INDEX="$3"
readonly PUSH_IMAGE_REPOSITORY_FILE="$4"
readonly PUSH_IMAGE_WO_TAGS="$5"
readonly PUSH_IMAGE_WO_REPOSITORY="$6"
readonly PUSH_IMAGE_CRLF_TAGS="$7"
readonly PUSH_IMAGE_CRLF_REPOSITORY_FILE="$8"
readonly IMAGE="$9"

# start a registry
output=$(mktemp)
$CRANE registry serve --address=localhost:0 >> $output 2>&1 &
timeout=$((SECONDS+10))
while [ "${SECONDS}" -lt "${timeout}" ]; do
    port="$(cat $output | sed -nr 's/.+serving on port ([0-9]+)/\1/p')"
    [ -n "${port}" ] && break
done
REGISTRY="localhost:$port"

# should push image with default tags
REPOSITORY="${REGISTRY}/local" 
"${PUSH_IMAGE}" --repository "${REPOSITORY}"
"${CRANE}" digest "$REPOSITORY:latest"

# should push image_index with default tags
REPOSITORY="${REGISTRY}/local-index" 
"${PUSH_IMAGE_INDEX}" --repository "${REPOSITORY}"
"${CRANE}" digest "$REPOSITORY:nightly"


# should push image without default tags
REPOSITORY="${REGISTRY}/local-wo-tags" 
"${PUSH_IMAGE_WO_TAGS}" --repository "${REPOSITORY}"
TAGS=$("${CRANE}" ls "$REPOSITORY")
if [ -n "${TAGS}" ]; then 
    echo "image is not supposed to have any tags but got"
    echo "${TAGS}"
    exit 1
fi


# should push image to the repository defined in the file
set -ex
REPOSITORY="${REGISTRY}/repository-file"
"${PUSH_IMAGE_REPOSITORY_FILE}" --repository "${REPOSITORY}"
"${CRANE}" digest "$REPOSITORY:latest"


# should push image with the --tag flag.
REPOSITORY="${REGISTRY}/local-flag-tag" 
"${PUSH_IMAGE_WO_TAGS}" --repository "${REPOSITORY}" --tag "custom"
TAGS=$("${CRANE}" ls "$REPOSITORY")
if [ "${TAGS}" != "custom" ]; then 
    echo "image is supposed to have custom tag but got"
    echo "${TAGS}"
    exit 1
fi

# should push image without repository with default tags
REPOSITORY="${REGISTRY}/local-wo-repository"
"${PUSH_IMAGE_WO_REPOSITORY}" --repository "${REPOSITORY}"
"${CRANE}" digest "$REPOSITORY:latest"

# should push image with the tags from a file with Windows line endings
REPOSITORY="${REGISTRY}/local-crlf-tags"
"${PUSH_IMAGE_CRLF_TAGS}" --repository "${REPOSITORY}"
"${CRANE}" digest "$REPOSITORY:latest"
"${CRANE}" digest "$REPOSITORY:nightly"
"${CRANE}" ls "$REPOSITORY" | grep -Fx 'example*'

# should push image with default tags when the environment is close to the limit of 32000 bytes that
# xargs of Git for Windows has
REPOSITORY="${REGISTRY}/local-large-environment"
LARGE_VARIABLE="$(printf '%030000d' 0)" "${PUSH_IMAGE}" --repository "${REPOSITORY}"
"${CRANE}" digest "$REPOSITORY:latest"

# should push image to the repository from a file with Windows line endings. The port of the
# registry is not known at build time, so it is the proxy for the host in the file.
HTTP_PROXY="http://${REGISTRY}" HTTPS_PROXY="http://${REGISTRY}" "${PUSH_IMAGE_CRLF_REPOSITORY_FILE}"
"${CRANE}" digest "${REGISTRY}/crlf-repository-file:latest"

# should tag the reference that crane pushed. With --index that is the index of the layout and not
# the image in it. crane uploads that index to the digest of the image, so its registry can't serve
# the image afterwards and the tag fails. Check which reference the script wanted to tag.
REPOSITORY="${REGISTRY}/local-flag-index"
"${PUSH_IMAGE_WO_TAGS}" --repository "${REPOSITORY}" --tag "custom" --index || true
INDEX_SHA256=$(sha256sum "${IMAGE}/index.json" 2>/dev/null || shasum -a 256 "${IMAGE}/index.json")
grep "GET /v2/local-flag-index/manifests/sha256:${INDEX_SHA256:0:64}" "${output}"
