#!/bin/bash
# Run inside an Xvfb session with a window manager. Only temporary app data is used.
set -euo pipefail

bundle=$(realpath "${1:?Pass the Linux bundle directory}")
test -x "$bundle/qingluan"
test -x "$bundle/node"
root=$(mktemp -d)
app_pid=
runtime_pid=
wm_pid=

cleanup() {
  if [[ -n $app_pid ]]; then kill "$app_pid" 2>/dev/null || true; fi
  if [[ -n $runtime_pid ]]; then kill "$runtime_pid" 2>/dev/null || true; fi
  if [[ -n $wm_pid ]]; then kill "$wm_pid" 2>/dev/null || true; fi
  rm -rf "$root"
}
trap cleanup EXIT
trap 'if [[ -f $root/client.log ]]; then cat "$root/client.log" >&2; fi; if [[ -f $root/wm.log ]]; then cat "$root/wm.log" >&2; fi' ERR

export HOME="$root" XDG_DATA_HOME="$root/data" XDG_CONFIG_HOME="$root/config"
export XDG_CACHE_HOME="$root/cache" QINGLUAN_DATA_DIR="$root/runtime"
# Xvfb checks the native window and process lifecycle, not the OpenGL driver.
# Mesa's software OpenGL path can crash during Flutter shutdown (flutter/flutter#132404).
export QINGLUAN_STARTUP_TRACE=1 FLUTTER_LINUX_RENDERER=software GDK_BACKEND=x11
unset QINGLUAN_NODE_PATH QINGLUAN_RUNTIME_ENTRY QINGLUAN_SPIKE_NODE
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"

openbox >"$root/wm.log" 2>&1 &
wm_pid=$!
cd "$root"
"$bundle/qingluan" >"$root/client.log" 2>&1 &
app_pid=$!

window=
for ((i=0; i<60; i++)); do
  if ! kill -0 "$app_pid" 2>/dev/null; then
    echo 'Desktop exited before its window and Runtime were ready' >&2
    wait "$app_pid"
    exit 1
  fi
  window=$(wmctrl -lp 2>/dev/null | awk -v pid="$app_pid" '$3 == pid {print $1; exit}' || true)
  if [[ -n $window ]] && grep -q 'client.startup handshake' "$root/client.log"; then
    break
  fi
  sleep 1
done
test -n "$window"
grep -q 'client.startup handshake' "$root/client.log"
test -f "$QINGLUAN_DATA_DIR/qingluan.sqlite"

# Confirm the app actually chose its own bundled Node rather than system Node.
for pid in $(pgrep -P "$app_pid" || true); do
  if [[ $(readlink "/proc/$pid/exe" 2>/dev/null || true) == "$bundle/node" ]]; then
    runtime_pid=$pid
    break
  fi
done
test -n "$runtime_pid"

# GTK's native minimum-size hint is expressed in X11 client pixels.
xprop -id "$window" WM_NORMAL_HINTS | tee "$root/window-hints"
grep -Eq 'minimum size: 900 by 600' "$root/window-hints"

# Request ordinary WM_DELETE_WINDOW, not a forced process termination.
wmctrl -ic "$window"
for ((i=0; i<30; i++)); do
  if ! kill -0 "$app_pid" 2>/dev/null; then break; fi
  sleep 1
done
if kill -0 "$app_pid" 2>/dev/null; then
  echo 'Desktop did not exit after native window close' >&2
  exit 1
fi
wait "$app_pid"
app_pid=
if kill -0 "$runtime_pid" 2>/dev/null; then
  echo 'Bundled Runtime remained alive after desktop exit' >&2
  exit 1
fi
runtime_pid=
echo 'Linux native window, bundled Runtime startup and normal close passed'
