#!/bin/bash
set -euo pipefail
target=$1
cd "$(dirname "$0")/.."
version=$(cat VERSION)
bun scripts/version.mjs --check
out="$PWD/release-candidate"
mkdir -p "$out"
staging=$(mktemp -d)
mounted=false
cleanup() {
  if [[ $mounted == true ]]; then hdiutil detach "$staging/mount" >/dev/null; fi
  rm -rf "$staging"
}
trap cleanup EXIT

case "$target" in
  linux-x64)
    bundle=apps/client/build/linux/x64/release/bundle
    test -x "$bundle/qingluan"
    test -f "$bundle/runtime/LICENSE.bun.md"
    test "$(BUN_BE_BUN=1 "$bundle/runtime/qingluan-runtime" -p 'process.platform + "-" + process.arch')" = linux-x64
    name="Qingluan-$version-linux-x64"
    cp -a "$bundle" "$staging/$name"
    cp LICENSE "$staging/$name/LICENSE"
    package="$out/$name.tar.gz"
    tar -czf "$package" -C "$staging" "$name"
    tar -tzf "$package" > "$staging/list"
    grep -Fx "$name/qingluan" "$staging/list"
    grep -Fx "$name/runtime/qingluan-runtime" "$staging/list"
    ;;
  macos-arm64|macos-x64)
    app=apps/client/build/macos/Build/Products/Release/qingluan.app
    arch=arm64
    if [[ $target == macos-x64 ]]; then arch=x86_64; fi
    test "$(uname -m)" = "$arch"
    test "$(lipo -archs "$app/Contents/MacOS/qingluan")" = "$arch"
    test "$(lipo -archs "$app/Contents/Resources/runtime/qingluan-runtime")" = "$arch"
    test -f "$app/Contents/Resources/runtime/LICENSE.bun.md"
    mkdir "$staging/image" "$staging/mount"
    ditto "$app" "$staging/image/Qingluan.app"
    ln -s /Applications "$staging/image/Applications"
    cp LICENSE "$staging/image/LICENSE.txt"
    package="$out/Qingluan-$version-$target.dmg"
    hdiutil create -format UDZO -volname Qingluan -srcfolder "$staging/image" "$package"
    hdiutil verify "$package"
    hdiutil attach -readonly -nobrowse -mountpoint "$staging/mount" "$package"
    mounted=true
    test "$(lipo -archs "$staging/mount/Qingluan.app/Contents/MacOS/qingluan")" = "$arch"
    test "$("$staging/mount/Qingluan.app/Contents/Resources/runtime/qingluan-runtime" --version)" = "$version"
    hdiutil detach "$staging/mount"
    mounted=false
    ;;
  *) echo "Unsupported package target: $target" >&2; exit 1 ;;
esac
bun scripts/release-manifest.mjs "$target" "$package"
