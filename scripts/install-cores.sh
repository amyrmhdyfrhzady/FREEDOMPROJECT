set -euo pipefail
mkdir -p "$RUNNER_TEMP/freedom-cores"

download_release_asset() {
  local repo tag asset_name output release_json asset_id
  repo="$1"
  tag="$2"
  asset_name="$3"
  output="$4"

  release_json=$(curl -fsSL --retry 3 --connect-timeout 20 --max-time 60 \
    -H "Authorization: Bearer ${GH_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/${repo}/releases/tags/${tag}")
  asset_id=$(jq -er --arg name "$asset_name" \
    '.assets[] | select(.name == $name) | .id' <<< "$release_json") || {
      echo "Release asset not found: ${repo}@${tag}/${asset_name}" >&2
      return 1
    }

  # Use the GitHub REST asset endpoint instead of browser_download_url.
  # This avoids failures on GitHub's /releases/download redirect path.
  curl -fL --retry 3 --retry-all-errors --connect-timeout 20 --max-time 180 \
    -H "Authorization: Bearer ${GH_TOKEN}" \
    -H "Accept: application/octet-stream" \
    "https://api.github.com/repos/${repo}/releases/assets/${asset_id}" \
    -o "$output"
}

install_xray() {
  local version archive
  version="${XRAY_VERSION:-latest}"
  if [ "$version" = latest ]; then
    version=$(curl -fsSL --retry 3 --connect-timeout 20 --max-time 60 \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github+json" \
      https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -er '.tag_name')
  fi
  archive="$RUNNER_TEMP/freedom-cores/xray.zip"
  download_release_asset "XTLS/Xray-core" "$version" "Xray-linux-64.zip" "$archive"
  mkdir -p "$RUNNER_TEMP/freedom-cores/xray-extract"
  unzip -oq "$archive" -d "$RUNNER_TEMP/freedom-cores/xray-extract"
  install "$RUNNER_TEMP/freedom-cores/xray-extract/xray" "$RUNNER_TEMP/freedom-cores/xray"
}

install_singbox() {
  local version tag archive dir
  version="${SING_BOX_VERSION:-latest}"
  if [ "$version" = latest ]; then
    tag=$(curl -fsSL --retry 3 --connect-timeout 20 --max-time 60 \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github+json" \
      https://api.github.com/repos/SagerNet/sing-box/releases/latest | jq -er '.tag_name')
  else
    tag="$version"
  fi
  archive="$RUNNER_TEMP/freedom-cores/sing-box.tar.gz"
  download_release_asset "SagerNet/sing-box" "$tag" \
    "sing-box-${tag#v}-linux-amd64.tar.gz" "$archive"
  mkdir -p "$RUNNER_TEMP/freedom-cores/sing-box-extract"
  tar -xzf "$archive" -C "$RUNNER_TEMP/freedom-cores/sing-box-extract"
  dir=$(find "$RUNNER_TEMP/freedom-cores/sing-box-extract" -type f -name sing-box -print -quit)
  test -n "$dir"
  install "$dir" "$RUNNER_TEMP/freedom-cores/sing-box"
}

install_xray
install_singbox
echo "$RUNNER_TEMP/freedom-cores" >> "$GITHUB_PATH"
