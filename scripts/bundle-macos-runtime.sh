#!/bin/bash
set -euo pipefail
if [[ ${CONFIGURATION:-} == Debug && ${QINGLUAN_BUNDLE_RUNTIME:-} != 1 ]]; then exit 0; fi
app=${1:-${BUILT_PRODUCTS_DIR:-}/${FULL_PRODUCT_NAME:-}}
[[ $app == *.app && -d $app/Contents/Resources ]] || { echo 'error: 需要已构建的 .app' >&2; exit 1; }
resources="$app/Contents/Resources"
exe="$app/Contents/MacOS/${EXECUTABLE_NAME:-$(basename "$app" .app)}"
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo/apps/runtime"
# Xcode 的脚本环境不一定继承终端的 PATH。
export PATH="$HOME/.local/share/mise/shims:$HOME/.bun/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
bun run build
[[ $(lipo -archs "$exe") == "$(lipo -archs dist/qingluan-runtime)" ]] || { echo 'error: Flutter 与 Runtime 需使用同一原生架构' >&2; exit 1; }
rm -rf "$resources/node" "$resources/runtime"
mkdir "$resources/runtime"
cp dist/{qingluan-runtime,photon_rs_bg.wasm,package.json,LICENSE*} "$resources/runtime/"
codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" "$resources/runtime/qingluan-runtime"
