#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "${repo_root}"

if [[ $# -ne 0 ]]; then
    echo "Usage: ./release_script.sh" >&2
    exit 2
fi

branch="$(git branch --show-current)"
if [[ "${branch}" != "main" ]]; then
    echo "Releases must run from main (current branch: ${branch:-detached HEAD})." >&2
    exit 1
fi

git fetch --tags origin "+refs/heads/main:refs/remotes/origin/main"
if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
    echo "Local main must match origin/main before releasing." >&2
    exit 1
fi
if [[ -n "$(git status --porcelain)" ]]; then
    echo "Working tree must be clean before releasing." >&2
    exit 1
fi

registry="${DOCKER_REPO_NAME:-artifactory.devhub-cloud.cisco.com/acc-software-qa-docker}"
registry="${registry%/}"
release_version_seed="1.0.0"
images=("sphinx" "sphinx-latexpdf" "sphinx-ci")

semver_is_greater() {
    local left_major left_minor left_patch right_major right_minor right_patch
    IFS='.' read -r left_major left_minor left_patch <<< "$1"
    IFS='.' read -r right_major right_minor right_patch <<< "$2"
    if (( left_major != right_major )); then
        (( left_major > right_major ))
    elif (( left_minor != right_minor )); then
        (( left_minor > right_minor ))
    else
        (( left_patch > right_patch ))
    fi
}

version_tags=("${release_version_seed}")
while IFS=$'\t' read -r tag subject; do
    [[ "${subject}" == "Container release: "* ]] || continue
    version="${subject#Container release: }"
    version="${version%% *}"
    [[ "${version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || continue
    version_tags+=("${version}")
done < <(git for-each-ref --format='%(refname:strip=2)%09%(contents:subject)' refs/tags)

latest_version=""
for version in "${version_tags[@]}"; do
    if [[ -z "${latest_version}" ]] || semver_is_greater "${version}" "${latest_version}"; then
        latest_version="${version}"
    fi
done
if [[ "${latest_version%%.*}" -lt 1 ]]; then
    release_version="1.0.0"
else
    major="${latest_version%%.*}"
    rest="${latest_version#*.}"
    minor="${rest%%.*}"
    release_version="${major}.$((minor + 1)).0"
fi

release_tag="${release_version}"
if git show-ref --verify --quiet "refs/tags/${release_tag}"; then
    echo "Release tag already exists: ${release_tag}" >&2
    exit 1
fi

echo "Building and publishing ${#images[@]} image(s) at ${registry} with tag ${release_version}"
DOCKER_REPO_NAME="${registry}" DOCKER_VER="${release_version}" \
    PLATFORMS="linux/amd64,linux/arm64/v8" \
    PUBLISH_PLATFORMS="linux/amd64,linux/arm64/v8" make publish

image_digest_refs=()
for image in "${images[@]}"; do
    image_ref="${registry}/${image}:${release_version}"
    digest="$(docker buildx imagetools inspect "${image_ref}" | awk '/^Digest:/ {print $2; exit}')"
    if [[ ! "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
        echo "Failed to verify the published image digest for ${image_ref}" >&2
        exit 1
    fi
    image_digest_refs+=("${registry}/${image}@${digest}")
    echo "Verified ${image_ref} -> ${registry}/${image}@${digest}"
done

git fetch origin "+refs/heads/main:refs/remotes/origin/main"
if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
    echo "origin/main moved during the image build; refusing to tag a non-current main commit." >&2
    exit 1
fi
if [[ -n "$(git status --porcelain)" ]]; then
    echo "The image build changed the working tree; refusing to create a release tag." >&2
    exit 1
fi

tag_created=0
tag_pushed=0
cleanup_local_tag() {
    if [[ "${tag_created}" -eq 1 && "${tag_pushed}" -eq 0 ]]; then
        git tag -d "${release_tag}" >/dev/null
    fi
}
trap cleanup_local_tag EXIT

git tag -a "${release_tag}" -m "Container release: ${release_version} from origin/main" -m "Artifacts: ${image_digest_refs[*]}"
tag_created=1
git push origin "${release_tag}"
tag_pushed=1

echo "Release complete: ${release_tag}"
for image in "${images[@]}"; do
    echo "  ${registry}/${image}:${release_version}"
done
