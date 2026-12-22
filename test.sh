#!/bin/sh
# Smoke test: ./test.sh [IMAGE]. Needs arm64, or QEMU user emulation:
#   docker run --privileged --rm tonistiigi/binfmt --install arm64
set -eu
image=${1:-ghcr.io/openslash/openharmony-rootfs:7.0}
docker run --rm --network none --platform linux/arm64 "$image" sh -ec '
  [ "$(uname -m)" = aarch64 ]
  [ -x /lib/ld-musl-aarch64.so.1 ]
  echo ok > /tmp/probe && [ "$(cat /tmp/probe)" = ok ]
  [ "$(printf "b\na\n" | sort | head -n 1)" = a ]
  [ -z "$(ls / 2>&1 > /dev/null)" ] # musl must not complain about the container
'
echo "$image: ok"
