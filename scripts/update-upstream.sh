#!/usr/bin/env bash

set -euo pipefail

upstream_url="${UPSTREAM_URL:-https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_amd64.deb}"
etag_file="${ETAG_FILE:-.github/upstream-etag}"
package_file="${PACKAGE_FILE:-package.nix}"
force_update="${FORCE_UPDATE:-false}"

for command in curl dpkg-deb nix sed; do
  if ! command -v "$command" >/dev/null; then
    echo "Required command not found: $command" >&2
    exit 1
  fi
done

latest_etag="$({ curl --fail --silent --show-error --head --location \
  --retry 3 --retry-all-errors "$upstream_url"; } \
  | tr -d '\r' \
  | sed -n 's/^[Ee][Tt][Aa][Gg]:[[:space:]]*//p' \
  | tail -n 1)"

if [ -z "$latest_etag" ]; then
  echo "The upstream response did not contain an ETag" >&2
  exit 1
fi

current_file_etag=""
if [ -f "$etag_file" ]; then
  current_file_etag="$(tr -d '\r\n' < "$etag_file")"
fi
known_etag="${KNOWN_ETAG:-$current_file_etag}"

if [ "$force_update" != "true" ] && [ "$latest_etag" = "$known_etag" ]; then
  echo "Upstream artifact is unchanged: $latest_etag"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "changed=false" >> "$GITHUB_OUTPUT"
  fi
  exit 0
fi

temporary_directory="$(mktemp -d)"
trap 'rm -rf "$temporary_directory"' EXIT
deb_file="$temporary_directory/chatgpt_amd64.deb"

curl --fail --location --show-error --silent \
  --retry 3 --retry-all-errors \
  --output "$deb_file" \
  "$upstream_url"

upstream_package="$(dpkg-deb --field "$deb_file" Package)"
upstream_architecture="$(dpkg-deb --field "$deb_file" Architecture)"
upstream_version="$(dpkg-deb --field "$deb_file" Version)"

if [ "$upstream_package" != "chatgpt" ]; then
  echo "Unexpected Debian package name: $upstream_package" >&2
  exit 1
fi

if [ "$upstream_architecture" != "amd64" ]; then
  echo "Unexpected Debian architecture: $upstream_architecture" >&2
  exit 1
fi

if ! [[ "$upstream_version" =~ ^[0-9A-Za-z.+:~_-]+$ ]]; then
  echo "Unexpected Debian version: $upstream_version" >&2
  exit 1
fi

upstream_hash="$(nix hash file --type sha256 "$deb_file")"
current_version="$(sed -n 's/^  version = "\([^"]*\)";/\1/p' "$package_file")"
current_hash="$(sed -n 's/^    hash = "\([^"]*\)";/\1/p' "$package_file")"

if [ -z "$current_version" ] || [ -z "$current_hash" ]; then
  echo "Could not read the current version or hash from $package_file" >&2
  exit 1
fi

if [ "$upstream_version" = "$current_version" ] \
  && [ "$upstream_hash" = "$current_hash" ] \
  && [ "$latest_etag" = "$current_file_etag" ]; then
  echo "The artifact was reprocessed but package metadata is unchanged"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "changed=false" >> "$GITHUB_OUTPUT"
  fi
  exit 0
fi

sed -i \
  -e "s|^  version = \"$current_version\";|  version = \"$upstream_version\";|" \
  -e "s|^    hash = \"$current_hash\";|    hash = \"$upstream_hash\";|" \
  "$package_file"

sed -i \
  -e "s|^- Upstream preview: .*|- Upstream preview: \`$upstream_version\`|" \
  -e "s|^- Fixed Nix hash: .*|- Fixed Nix hash: \`$upstream_hash\`|" \
  README.md

sed -i \
  -e "s|^- 上游预览版本：.*|- 上游预览版本：\`$upstream_version\`|" \
  -e "s|^- 固定 Nix 哈希：.*|- 固定 Nix 哈希：\`$upstream_hash\`|" \
  README.zh-CN.md

printf '%s\n' "$latest_etag" > "$etag_file"

echo "Prepared ChatGPT update: $current_version -> $upstream_version"
echo "ETag: $latest_etag"
echo "Hash: $upstream_hash"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "changed=true"
    echo "version=$upstream_version"
    echo "previous_version=$current_version"
    echo "etag=$latest_etag"
    echo "hash=$upstream_hash"
  } >> "$GITHUB_OUTPUT"
fi
