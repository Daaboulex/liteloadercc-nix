#!/usr/bin/env bash
set -euo pipefail

output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "$1=$2" >>"$GITHUB_OUTPUT"
  else
    echo "$1=$2"
  fi
}
fail() {
  echo "::error::$2" >&2
  output "updated" "false"
  output "error_type" "$1"
  exit 1
}
retry_later() {
  echo "::warning::$1" >&2
  output "updated" "false"
  exit 2
}
pinned() {
  jq -r 'to_entries | map("\(.key) \(.value.version)") | join(", ")' "$sources"
}
write() {
  jq --arg name "$1" --arg field "$2" --arg value "$3" '.[$name][$field] = $value' "$sources" >"$sources.new"
  mv "$sources.new" "$sources"
}

config=.github/update.json
sources=$(jq -r '.versionFile' "$config")
placeholder="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
output "package_name" "$(jq -r '.package' "$config")"
output "upstream_url" "https://github.com/$(jq -r '.liteloadercc | "\(.owner)/\(.repo)"' "$sources")"
output "old_version" "$(pinned)"

moved=0
for name in $(jq -r 'keys[]' "$sources"); do
  owner=$(jq -r --arg name "$name" '.[$name].owner' "$sources")
  repo=$(jq -r --arg name "$name" '.[$name].repo' "$sources")
  current=$(jq -r --arg name "$name" '.[$name].version' "$sources")
  if ! tags=$(curl -fsSL --retry 3 --retry-all-errors ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
    "https://api.github.com/repos/$owner/$repo/tags?per_page=100"); then
    retry_later "GitHub did not list the tags of $owner/$repo"
  fi
  tag=$(jq -r '.[].name | select(test("^v[0-9]+\\.[0-9]+\\.[0-9]+$"))' <<<"$tags" | sort -V | tail -n 1)
  if [ -z "$tag" ]; then
    fail "no-matching-tag" "$owner/$repo has no tag of the form v1.2.3"
  fi
  latest=${tag#v}
  if [ "$latest" = "$current" ]; then
    echo "==> $name $current is the newest tag" >&2
    continue
  fi
  if [ "$(printf '%s\n' "$current" "$latest" | sort -V | tail -n 1)" != "$latest" ]; then
    fail "version-read" "the newest tag of $owner/$repo is $latest, older than the pinned $current"
  fi
  echo "==> $name $current -> $latest" >&2
  write "$name" version "$latest"
  write "$name" hash "$placeholder"
  if fetched=$(nix build ".#$name.src" --no-link 2>&1); then
    fail "hash-extraction" "the source of $name was accepted with a placeholder hash"
  fi
  hash=$(sed -n "s/^ *got: *\(sha256-.*\)\$/\1/p" <<<"$fetched")
  if [ -z "$hash" ]; then
    printf "%s\n" "$fetched" >&2
    fail "hash-extraction" "the source of $name gave no hash; the output is above"
  fi
  write "$name" hash "$hash"
  moved=1
done

if [ "$moved" = 0 ]; then
  output "updated" "false"
  exit 0
fi
output "new_version" "$(pinned)"

if ! nix flake check --keep-going --no-eval-cache --print-build-logs; then
  fail "build-error" "the checks fail at $(pinned); a source that was not read fails sources-reviewed, which names what to read"
fi
if ! nix build .#default --no-link; then
  fail "build-error" "the loader does not build at $(pinned)"
fi
output "updated" "true"
