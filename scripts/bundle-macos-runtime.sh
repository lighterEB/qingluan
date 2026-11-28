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

locate_node() {
  local candidate resolved version
  for candidate in "$@"; do
    [[ -n $candidate ]] || continue
    resolved=$(command -v "$candidate") || continue
    if [[ -f $resolved && -x $resolved ]] &&
      version=$("$resolved" -e 'require("node:sqlite"); process.stdout.write(process.versions.node)' 2>/dev/null) &&
      [[ $version == 26.* ]]; then
      printf '%s/%s\n' "$(cd "$(dirname "$resolved")" && pwd)" "$(basename "$resolved")"
      return 0
    fi
  done
  return 1
}

if ! node_path=$(locate_node "${QINGLUAN_NODE_PATH:-}" "${NODE_BINARY:-}"); then
  while IFS= read -r candidate; do
    if node_path=$(locate_node "$candidate"); then
      break
    fi
  done < <(printf '%s\n' "${HOME:-}/.local/share/mise/installs/node/26."*/bin/node | LC_ALL=C sort -Vr)
fi
if [[ -z $node_path ]] && ! node_path=$(locate_node node); then
  echo 'error: 未找到支持 node:sqlite 的 Node.js 26。请通过 mise 安装，或设置 QINGLUAN_NODE_PATH。' >&2
  exit 1
fi

node_dir=$(dirname "$node_path")
npm_path="$node_dir/npm"
if [[ ! -x $npm_path ]]; then
  echo "error: 未找到与 Node.js 配套的 npm：$npm_path" >&2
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
rm -rf "$resources/runtime" "$resources/node"
mkdir -p "$resources/runtime" "$resources/node"
cp -R "$runtime_dir/dist" "$runtime_dir/package.json" "$cache_dir/node_modules" "$resources/runtime/"
cp "$node_path" "$resources/node/node"
chmod 755 "$resources/node/node"

if [[ $(uname -s) == Darwin ]] && command -v codesign >/dev/null; then
  identity=${EXPANDED_CODE_SIGN_IDENTITY:--}
  codesign --force --sign "$identity" "$resources/node/node"
  while IFS= read -r -d '' binary; do
    if [[ $(file -b "$binary") == Mach-O* ]]; then
      codesign --force --sign "$identity" "$binary"
    fi
  done < <(find "$resources/runtime/node_modules" -type f \( -perm -100 -o -name '*.node' -o -name '*.dylib' \) -print0)
fi
