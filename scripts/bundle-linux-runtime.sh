#!/bin/bash
set -euo pipefail

bundle=${1:?Pass the Linux bundle directory}
target=${2:?Pass the Flutter target platform}
bundle=$(realpath "$bundle")
test -d "$bundle"

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
runtime_dir="$repo_dir/apps/runtime"

# Linux builds are native. Use the locked Node distribution already installed
# for the build, including its matching npm and Node license.
node_path=$(realpath "$(command -v "${QINGLUAN_NODE_PATH:-node}")")
node_dir=$(dirname "$node_path")
version=$("$node_path" -p 'require(process.argv[1]).engines.node' "$runtime_dir/package.json")
if [[ $("$node_path" -p 'process.platform + "-" + process.arch') != "$target" ||
      $("$node_path" -p 'process.versions.node') != "$version" ]]; then
  echo "Expected Node.js $version for $target" >&2
  exit 1
fi
"$node_path" -e 'require("node:sqlite")'
npm_path="$node_dir/npm"
test -x "$npm_path"
npm_root=$("$node_path" -e 'const fs=require("node:fs"); const path=require("node:path"); process.stdout.write(path.dirname(path.dirname(fs.realpathSync(process.argv[1]))))' "$npm_path")
test -f "$npm_root/bin/npm-cli.js"
test -f "$npm_root/bin/npx-cli.js"
test -f "$node_dir/../LICENSE"
export PATH="$node_dir:$PATH"

(
  cd "$runtime_dir"
  "$npm_path" run build
)

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
cp "$runtime_dir/package.json" "$runtime_dir/package-lock.json" "$staging/"
(
  cd "$staging"
  "$npm_path" ci --omit=dev --ignore-scripts
)

test ! -e "$bundle/runtime"
test ! -e "$bundle/node_modules/npm"
mkdir -p "$bundle/runtime" "$bundle/node_modules"
cp -a "$runtime_dir/dist" "$runtime_dir/package.json" "$staging/node_modules" "$bundle/runtime/"
install -m 755 "$node_path" "$bundle/node"
install -m 644 "$node_dir/../LICENSE" "$bundle/node-LICENSE"
cp -a "$npm_root" "$bundle/node_modules/npm"
ln -sfn node_modules/npm/bin/npm-cli.js "$bundle/npm"
ln -sfn node_modules/npm/bin/npx-cli.js "$bundle/npx"

PATH="$bundle:$PATH" "$bundle/npm" --version
PATH="$bundle:$PATH" "$bundle/npx" --version
