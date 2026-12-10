#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "${repo_root}"

if [[ $# -ne 1 || ! "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z]+)?$ ]]; then
    echo "Usage: ./release_script.sh <image-revision> (for example 7.1.2-hardened.1)" >&2
    exit 2
fi
version="$1"
tag="images-${version}"
branch="$(git branch --show-current)"
if [[ "${branch}" != master ]]; then
    echo "Releases must run from master (current branch: ${branch:-detached HEAD})." >&2
    exit 1
fi

git fetch --tags origin
if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/master)" ]]; then
    echo "Local master must match origin/master before releasing." >&2
    exit 1
fi
if [[ -n "$(git status --porcelain)" ]]; then
    echo "Working tree must be clean before releasing." >&2
    exit 1
fi
if git show-ref --verify --quiet "refs/tags/${tag}"; then
    echo "Release tag already exists: ${tag}" >&2
    exit 1
fi

registry="${DOCKER_REPO_NAME:-artifactory.devhub-cloud.cisco.com/acc-software-qa-docker}"
registry="${registry%/}"
DOCKER_VER="${version}" make publish

tags=()
digests=()
for name in sphinx sphinx-latexpdf sphinx-ci; do
    image="${registry}/${name}:${version}"
    digest="$(docker buildx imagetools inspect "${image}" | awk '/^Digest:/ {print $2; exit}')"
    if [[ ! "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
        echo "Failed to verify the published image digest for ${image}" >&2
        exit 1
    fi
    tags+=("${image}")
    digests+=("${registry}/${name}@${digest}")
    echo "Verified ${image} -> ${registry}/${name}@${digest}"
done

tag_created=0
tag_pushed=0
cleanup_tag() {
    if [[ "${tag_created}" -eq 1 && "${tag_pushed}" -eq 0 ]]; then
        git tag -d "${tag}" >/dev/null
    fi
}
trap cleanup_tag EXIT
git tag -a "${tag}" -m "Release Sphinx images ${version}: ${digests[*]}"
tag_created=1
git push origin "${tag}"
tag_pushed=1

echo "Release complete: ${tag}"
