#!/bin/bash
set -euo pipefail
bundle=$(realpath "${1:?Pass the Linux bundle directory}")
target=${2:?Pass the Flutter target platform}
[[ -d $bundle && ! -e $bundle/runtime ]]
cd "$(dirname "$0")/../apps/runtime"
[[ $(bun -p 'process.platform + "-" + process.arch') == "$target" ]] || { echo "Expected native Bun for $target" >&2; exit 1; }
bun run build
mkdir "$bundle/runtime"
install -m 755 dist/qingluan-runtime "$bundle/runtime/"
install -m 644 dist/{photon_rs_bg.wasm,package.json,LICENSE*} "$bundle/runtime/"
