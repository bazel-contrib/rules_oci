#!/usr/bin/env bash
set -o pipefail -o errexit -o nounset

{{BASH_RLOCATION_FUNCTION}}

runfiles_export_envvars

readonly CRANE="$(rlocation "{{crane_path}}")"
readonly JQ="$(rlocation "{{jq_path}}")"
readonly IMAGE_DIR="$(rlocation "{{image_dir}}")"
readonly TAGS_FILE="$(rlocation "{{tags}}")"
readonly FIXED_ARGS=({{fixed_args}})
readonly REPOSITORY_FILE="$(rlocation "{{repository_file}}")"

REPOSITORY=""
if [ -f "$REPOSITORY_FILE" ] ; then
  REPOSITORY=$(tr -d '\r\n' < "$REPOSITORY_FILE")
fi

# set $@ to be FIXED_ARGS+$@
ALL_ARGS=(${FIXED_ARGS[@]+"${FIXED_ARGS[@]}"} $@)
if [[ ${#ALL_ARGS[@]} -gt 0 ]]; then
  set -- ${ALL_ARGS[@]}
fi

TAGS=()

# global crane flags to be passed with every crane invocation
GLOBAL_FLAGS=()

# this will hold args specific to `crane push``
ARGS=()

while (( $# > 0 )); do
  case $1 in
    (--allow-nondistributable-artifacts|--insecure|-v|--verbose)
      GLOBAL_FLAGS+=( "$1" )
      shift;;
    (--platform)
      GLOBAL_FLAGS+=( "--platform" "$2" )
      shift
      shift;;
    (-t|--tag)
      TAGS+=( "$2" )
      shift
      shift;;
    (--tag=*) 
      TAGS+=( "${1#--tag=}" )
      shift;;
    (-r|--repository)
      REPOSITORY="$2"
      shift
      shift;;
    (--repository=*)
      REPOSITORY="${1#--repository=}"
      shift;;
    (*) 
      ARGS+=( "$1" )
      shift;;
  esac
done

if [[ -z "${REPOSITORY}" ]]; then
  echo "ERROR: repository not set. Please pass --repository flag." >&2
  exit 1
fi

DIGEST=$("${JQ}" -r '.manifests[0].digest' "${IMAGE_DIR}/index.json")

# crane prints the reference of what it pushed. With --index its digest is not ${DIGEST}.
REF=$("${CRANE}" push "${GLOBAL_FLAGS[@]+"${GLOBAL_FLAGS[@]}"}" "${IMAGE_DIR}" "${REPOSITORY}@${DIGEST}" "${ARGS[@]+"${ARGS[@]}"}")
echo "${REF}"

for tag in "${TAGS[@]+"${TAGS[@]}"}"
do
  "${CRANE}" tag "${GLOBAL_FLAGS[@]+"${GLOBAL_FLAGS[@]}"}" "${REF}" "${tag}"
done

if [[ -e "${TAGS_FILE:-}" ]]; then
  # write_file ends lines with \r\n on Windows. xargs fails there when the environment is large.
  # A for loop does not stop when reading its list fails, and it would expand a * in a tag.
  tags="$(tr -s '\r\t ' '\n' < "${TAGS_FILE}")"
  while IFS= read -r tag
  do
    [[ -n "${tag}" ]] || continue
    "${CRANE}" tag "${GLOBAL_FLAGS[@]+"${GLOBAL_FLAGS[@]}"}" "${REF}" "${tag}"
  done <<<"${tags}"
fi
