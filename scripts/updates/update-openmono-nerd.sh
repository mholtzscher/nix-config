#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: scripts/updates/update-openmono-nerd.sh <version|latest> [--validate]

Updates pkgs/openmono-nerd/default.nix from the anomalyco/openmono GitHub
release. The font is platform independent: one asset, OpenMonoNerd-<version>.zip,
whose GitHub digest becomes the package hash.
USAGE
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
  usage >&2
  exit 2
fi

requested_version="$1"
validate=false
if [[ $# -eq 2 ]]; then
  case "$2" in
    --validate) validate=true ;;
    *) usage >&2; exit 2 ;;
  esac
fi

for command in curl jq nix perl git; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Missing required command: $command" >&2
    exit 1
  fi
done

repo_root=$(git rev-parse --show-toplevel)
package_file="$repo_root/pkgs/openmono-nerd/default.nix"
if [[ ! -f "$package_file" ]]; then
  echo "Could not find package file: $package_file" >&2
  exit 1
fi

if [[ "$requested_version" == "latest" ]]; then
  release_url="https://api.github.com/repos/anomalyco/openmono/releases/latest"
else
  release_url="https://api.github.com/repos/anomalyco/openmono/releases/tags/v${requested_version#v}"
fi

release_json=$(curl --fail --silent --show-error --location "$release_url")
tag_name=$(jq -er '.tag_name | select(type == "string" and length > 0)' <<<"$release_json")
new_version="${tag_name#v}"
if [[ ! "$new_version" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "Invalid release version: $tag_name" >&2
  exit 1
fi
old_version=$(perl -ne 'print "$1\n" and exit if /version = "([^"]+)";/' "$package_file")

asset="OpenMonoNerd-${new_version}.zip"
digest=$(jq -r --arg name "$asset" '.assets[] | select(.name == $name) | .digest // empty' <<<"$release_json")
hex="${digest#sha256:}"
if [[ -z "$digest" || "$digest" == "$hex" ]]; then
  echo "Release $tag_name has no sha256 digest for $asset" >&2
  exit 1
fi
hash=$(nix hash convert --hash-algo sha256 --to sri "$hex")

NEW_VERSION="$new_version" HASH="$hash" perl -0pi -e '
  s/version = "[^"]+";/version = "$ENV{NEW_VERSION}";/;
  s/hash = "sha256-[^"]+";/hash = "$ENV{HASH}";/;
' "$package_file"

grep -Fq "version = \"$new_version\";" "$package_file" && grep -Fq "hash = \"$hash\";" "$package_file" || {
  echo "Error: failed to write version/hash into $package_file" >&2
  exit 1
}

echo "Updated openmono-nerd: $old_version -> $new_version"
echo "Hash: $hash"
echo "Updated files:"
echo "  $package_file"
if [[ "$validate" == true ]]; then
  "$repo_root/scripts/agent-validate.sh"
else
  echo "Next: ./scripts/agent-validate.sh"
fi
