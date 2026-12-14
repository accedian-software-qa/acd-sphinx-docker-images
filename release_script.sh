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
make_image_name_variable=""
image_refs_are_registry_qualified=0
legacy_release_tag_prefix="images-"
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
    version=""
    if [[ "${subject}" == "Container release: "* ]]; then
        version="${subject#Container release: }"
        version="${version%% *}"
    elif [[ "${tag}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "${subject}" == "Release "* ]]; then
        version="${tag}"
    elif [[ -n "${legacy_release_tag_prefix}" && "${tag}" == "${legacy_release_tag_prefix}"* ]]; then
        version="${tag#${legacy_release_tag_prefix}}"
    fi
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

echo "Building and publishing ${#images[@]} image(s) with tag ${release_version}"
make_env=("DOCKER_REPO_NAME=${registry}" "DOCKER_VER=${release_version}" \
    "PLATFORMS=linux/amd64,linux/arm64/v8" \
    "PUBLISH_PLATFORMS=linux/amd64,linux/arm64/v8")
if [[ -n "${make_image_name_variable}" ]]; then
    make_env+=("${make_image_name_variable}=${images[0]}")
fi
env "${make_env[@]}" make publish

image_digest_refs=()
image_refs=()
for image in "${images[@]}"; do
    if [[ "${image_refs_are_registry_qualified}" -eq 1 ]]; then
        image_ref="${image}:${release_version}"
        image_digest_ref="${image}@DIGEST"
    else
        image_ref="${registry}/${image}:${release_version}"
        image_digest_ref="${registry}/${image}@DIGEST"
    fi
    digest="$(docker buildx imagetools inspect "${image_ref}" | awk '/^Digest:/ {print $2; exit}')"
    if [[ ! "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
        echo "Failed to verify the published image digest for ${image_ref}" >&2
        exit 1
    fi
    image_digest_ref="${image_digest_ref/DIGEST/${digest}}"
    image_refs+=("${image_ref}")
    image_digest_refs+=("${image_digest_ref}")
    echo "Verified ${image_ref} -> ${image_digest_ref}"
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
for image_ref in "${image_refs[@]}"; do
    echo "  ${image_ref}"
done
