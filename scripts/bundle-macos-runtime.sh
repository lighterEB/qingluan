#!/bin/bash
set -euo pipefail

if [[ ${CONFIGURATION:-} == Debug && ${QINGLUAN_BUNDLE_RUNTIME:-} != 1 ]]; then
  exit 0
fi

app_path=${1:-}
if [[ -z $app_path && -n ${BUILT_PRODUCTS_DIR:-} && -n ${FULL_PRODUCT_NAME:-} ]]; then
  app_path="$BUILT_PRODUCTS_DIR/$FULL_PRODUCT_NAME"
fi
if [[ $app_path != *.app || ! -d $app_path/Contents ]]; then
  echo 'error: 请传入已构建的 .app 路径，或通过 Xcode 构建青鸾。' >&2
  exit 1
fi

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
runtime_dir="$repo_dir/apps/runtime"
cache_root="$repo_dir/apps/client/build/runtime-bundle-cache"
node_version=$(plutil -extract engines.node raw -o - "$runtime_dir/package.json")
app_executable="$app_path/Contents/MacOS/${EXECUTABLE_NAME:-$(basename "$app_path" .app)}"
arch_list=$(lipo -archs "$app_executable")
read -r -a app_arches <<< "$arch_list"

# Match the locked Node release with the published macOS archive checksums.
node_archive_checksum() {
  case "$node_version/$1" in
    26.13.1/arm64) printf '%s\n' af6202f5370a3a5209e85dc543758dfd9f44c8726626a236730cd603a67a8559 ;;
    26.13.1/x64) printf '%s\n' 2693310b2820f9350d29524f21344e1c623875bab773457d55b2aceb9670716f ;;
    *)
      echo "error: 缺少 Node.js $node_version ($1) 的官方 macOS 归档校验值。" >&2
      return 1
      ;;
  esac
}

get_node_slice() (
  local arch=$1 node_arch=$1
  if [[ $arch == x86_64 ]]; then node_arch=x64; fi
  local release="node-v$node_version-darwin-$node_arch"
  local binary="$cache_root/$release/bin/node"
  if [[ ! -x $binary ]]; then
    local checksum staging_dir
    checksum=$(node_archive_checksum "$node_arch") || exit 1
    staging_dir=$(mktemp -d "$cache_root/.node.XXXXXX") || exit 1
    trap 'rm -rf "$staging_dir"' EXIT
    cd "$staging_dir" || exit 1
    curl --fail --silent --show-error --location --max-time 120 \
      --output "$release.tar.xz" "https://nodejs.org/dist/v$node_version/$release.tar.xz" || exit 1
    printf '%s  %s\n' "$checksum" "$release.tar.xz" | shasum -a 256 --check >&2 || exit 1
    tar -xf "$release.tar.xz" "$release/bin/node" || exit 1
    mkdir -p "$(dirname "$binary")" || exit 1
    mv "$release/bin/node" "$binary" || exit 1
  fi
  lipo "$binary" -verify_arch "$arch" || exit 1
  printf '%s\n' "$binary"
)

locate_node() {
  local candidate resolved version
  for candidate in "$@"; do
    [[ -n $candidate ]] || continue
    resolved=$(command -v "$candidate") || continue
    if [[ -f $resolved && -x $resolved ]] &&
      version=$("$resolved" -e 'require("node:sqlite"); process.stdout.write(process.versions.node)' 2>/dev/null) &&
      [[ $version == "$node_version" ]]; then
      printf '%s/%s\n' "$(cd "$(dirname "$resolved")" && pwd)" "$(basename "$resolved")"
      return 0
    fi
  done
  return 1
}

if ! node_path=$(locate_node \
    "${QINGLUAN_NODE_PATH:-}" "${NODE_BINARY:-}" \
    "${HOME:-}/.local/share/mise/installs/node/$node_version/bin/node" node); then
  echo "error: 未找到支持 node:sqlite 的 Node.js $node_version。请通过 mise 安装，或设置 QINGLUAN_NODE_PATH。" >&2
  exit 1
fi

node_dir=$(dirname "$node_path")
npm_path="$node_dir/npm"
if [[ ! -x $npm_path ]]; then
  echo "error: 未找到与 Node.js 配套的 npm：$npm_path" >&2
  exit 1
fi
# Use npm from the same locked Node.js installation.
npm_root=$("$node_path" -e 'const fs=require("node:fs"); const path=require("node:path"); process.stdout.write(path.dirname(path.dirname(fs.realpathSync(process.argv[1]))))' "$npm_path")
if [[ ! -f $npm_root/bin/npm-cli.js || ! -f $npm_root/bin/npx-cli.js ]]; then
  echo "error: 与 Node.js 配套的 npm 目录不完整。" >&2
  exit 1
fi
export PATH="$node_dir:$PATH"

(
  cd "$runtime_dir"
  "$npm_path" run build
)

cache_key=$(cd "$runtime_dir" && shasum -a 256 package.json package-lock.json | shasum -a 256 | cut -d ' ' -f 1)
cache_dir="$cache_root/$cache_key"
if [[ ! -d $cache_dir/node_modules ]]; then
  mkdir -p "$cache_root"
  staging_dir=$(mktemp -d "$cache_root/.install.XXXXXX")
  trap 'rm -rf "$staging_dir"' EXIT
  cp "$runtime_dir/package.json" "$runtime_dir/package-lock.json" "$staging_dir/"
  (
    cd "$staging_dir"
    "$npm_path" ci --omit=dev --ignore-scripts
  )
  "$node_path" --input-type=module -e '
    import { existsSync, renameSync } from "node:fs";
    const [staging, cache] = process.argv.slice(1);
    try {
      renameSync(staging, cache);
    } catch (error) {
      if (!["EEXIST", "ENOTEMPTY"].includes(error.code) || !existsSync(`${cache}/node_modules`)) throw error;
    }
  ' "$staging_dir" "$cache_dir"
fi

resources="$app_path/Contents/Resources"
mkdir -p "$cache_root"
node_slices=()
for arch in "${app_arches[@]}"; do
  node_slice=$(get_node_slice "$arch")
  node_slices+=("$node_slice")
done
rm -rf "$resources/runtime" "$resources/node"
mkdir -p "$resources/runtime" "$resources/node"
cp -R "$runtime_dir/dist" "$runtime_dir/package.json" "$cache_dir/node_modules" "$resources/runtime/"
if [[ ${#node_slices[@]} == 1 ]]; then
  cp "${node_slices[0]}" "$resources/node/node"
else
  lipo -create "${node_slices[@]}" -output "$resources/node/node"
fi
chmod 755 "$resources/node/node"
# The matching locked Node distribution includes its redistributable license.
cp "$node_dir/../LICENSE" "$resources/node/LICENSE"
mkdir -p "$resources/node/node_modules"
cp -R "$npm_root" "$resources/node/node_modules/npm"
ln -s node_modules/npm/bin/npm-cli.js "$resources/node/npm"
ln -s node_modules/npm/bin/npx-cli.js "$resources/node/npx"

if [[ $(uname -s) == Darwin ]] && command -v codesign >/dev/null; then
  identity=${EXPANDED_CODE_SIGN_IDENTITY:--}
  codesign --force --sign "$identity" "$resources/node/node"
  while IFS= read -r -d '' binary; do
    if [[ $(file -b "$binary") == Mach-O* ]]; then
      codesign --force --sign "$identity" "$binary"
    fi
  done < <(find "$resources/runtime/node_modules" -type f \( -perm -100 -o -name '*.node' -o -name '*.dylib' \) -print0)
fi
