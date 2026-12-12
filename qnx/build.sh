#!/bin/sh
# Build MQTT-C 1.1.7 for QNX 8.0 x86_64 (qcc, SDP 8.0).
#
# Prerequisites:
#   - QNX SDP 8.0 installed; environment sourced:
#       source /path/to/qnx800/qnxsdp-env.sh
#   - cmake, make, git, patch on the host.
#
# What it does: clones upstream MQTT-C at the pinned commit, applies the
# QNX patch, cross-compiles the library and the three example programs.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM=https://github.com/LiamBindle/MQTT-C.git
PINNED=102e59c14dd0e01770b357a462bd462c83de62e2   # v1.1.7

if [ -z "$QNX_HOST" ] || [ -z "$QNX_TARGET" ]; then
  echo "error: QNX_HOST/QNX_TARGET unset — source qnxsdp-env.sh first" >&2
  exit 1
fi

rm -rf "$ROOT/build-qnx" && mkdir "$ROOT/build-qnx"
git clone --quiet "$UPSTREAM" "$ROOT/build-qnx/src"
git -C "$ROOT/build-qnx/src" checkout --quiet "$PINNED"
cd "$ROOT/build-qnx/src"
patch -p1 < "$ROOT/patches/0001-qnx-include-sys-socket-h-in-unix-pal.patch"
cd "$ROOT/build-qnx"
cmake -S src -B cmake-build \
  -DCMAKE_TOOLCHAIN_FILE="$ROOT/qnx/qnx-x86_64.cmake" \
  -DCMAKE_MAKE_PROGRAM=/usr/bin/make \
  -DMQTT_C_EXAMPLES=ON -DMQTT_C_TESTS=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build cmake-build 2>&1 | tee build.log
echo "BUILD OK:"
find cmake-build -name '*.a' -o -name 'simple_publisher' \
  -o -name 'simple_subscriber' -o -name 'reconnect_subscriber' | sort
