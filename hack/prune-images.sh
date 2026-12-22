#!/usr/bin/env bash
# Deletes the container package versions in ghcr.io/<owner>/<name> that no tag needs anymore.
#
#   hack/prune-images.sh <owner> <name>
#
# Each weekly rebuild pushes a new manifest list per release and moves the tags to it.
# The old manifest list, its platform manifests and the referrers index under the tag
# sha256-<digest> (cosign signature and GitHub attestation; ghcr has no referrers API)
# stay behind as package versions. This script keeps every version reachable from a tag
# that is not such a referrers tag (vX.Y.Z, vX.Y, vX, latest, vX.Y.Z-immutable): the
# tagged manifest, its children, and the referrers of each, recursively. Everything else
# older than MIN_AGE_DAYS (default 7) is deleted; the age keeps the parts of a push that
# is still running. Deleted versions can be restored for 30 days (package settings).
#
# DRY_RUN=true only prints what would be deleted. Needs the GitHub CLI with a token that
# has admin access to the package (GITHUB_TOKEN of the repository that pushes it, with
# packages: write), curl and jq. The package must be public: manifests are read anonymously.
set -euo pipefail

owner="${1:?owner}"
name="${2:?name}"
min_age_days="${MIN_AGE_DAYS:-7}"
dry_run="${DRY_RUN:-false}"
api="orgs/${owner}/packages/container/${name}/versions"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

# gh api with retries on 5xx and network errors; --paginate can stop after one page, so
# pages are fetched one by one.
gh_api() {
  local attempt
  for attempt in 1 2 3 4; do
    if gh api "$@"; then
      return 0
    fi
    ((attempt < 4)) || return 1
    sleep $((attempt * 5))
  done
}

page=1
: >"${work}/versions.jsonl"
while :; do
  gh_api "${api}?per_page=100&page=${page}" >"${work}/page.json"
  jq -c '.[] | {id, digest: .name, created: .created_at, tags: .metadata.container.tags}' \
    "${work}/page.json" >>"${work}/versions.jsonl"
  (($(jq length "${work}/page.json") == 100)) || break
  page=$((page + 1))
done
total="$(wc -l <"${work}/versions.jsonl")"
echo "${total} versions in ghcr.io/${owner}/${name}" >&2

token="$(curl -fsS --retry 4 "https://ghcr.io/token?scope=repository:${owner}/${name}:pull" | jq -r .token)"
manifest() {
  curl -fsS --retry 4 -H "Authorization: Bearer ${token}" \
    -H "Accept: application/vnd.oci.image.index.v1+json,application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.docker.distribution.manifest.v2+json" \
    "https://ghcr.io/v2/${owner}/${name}/manifests/$1"
}

# Roots: versions with at least one tag that is not a referrers tag (sha256-<hex>,
# also the older sha256-<hex>.sig and .att of cosign 2).
mapfile -t queue < <(jq -r 'select(any(.tags[]; startswith("sha256-") | not)) | .digest' \
  "${work}/versions.jsonl")
if ((${#queue[@]} == 0)); then
  echo "::error::no tagged versions found, refusing to prune" >&2
  exit 1
fi
declare -A live=()
while ((${#queue[@]} > 0)); do
  digest="${queue[0]}"
  queue=("${queue[@]:1}")
  [[ -z "${live[${digest}]:-}" ]] || continue
  live["${digest}"]=1
  # Children of an index (platform manifests, BuildKit attestation manifests, signature
  # and attestation manifests of a referrers index). A failed read aborts the script:
  # an unread index must not make its children look unused.
  while read -r child; do
    queue+=("${child}")
  done < <(manifest "${digest}" | jq -r '.manifests[]?.digest')
  # Referrers of this digest.
  while read -r referrer; do
    queue+=("${referrer}")
  done < <(jq -r --arg t "sha256-${digest#sha256:}" \
    'select(any(.tags[]; . == $t or startswith($t + "."))) | .digest' "${work}/versions.jsonl")
done
echo "${#live[@]} versions are reachable from a tag" >&2

cutoff="$(date -u -d "-${min_age_days} days" +%Y-%m-%dT%H:%M:%SZ)"
deleted=0
while read -r id digest created; do
  [[ -z "${live[${digest}]:-}" ]] || continue
  # ISO 8601 times in UTC compare as strings.
  [[ "${created}" < "${cutoff}" ]] || continue
  if [[ "${dry_run}" == "true" ]]; then
    echo "would delete ${digest} (${created})" >&2
  else
    gh_api -X DELETE "${api}/${id}" >/dev/null
    echo "deleted ${digest} (${created})" >&2
  fi
  deleted=$((deleted + 1))
done < <(jq -r '[.id, .digest, .created] | @tsv' "${work}/versions.jsonl")
if [[ "${dry_run}" == "true" ]]; then
  echo "${deleted} of ${total} versions would be deleted" >&2
else
  echo "${deleted} of ${total} versions deleted" >&2
fi
