#!/bin/bash
# Builds the arm64 OpenHarmony root filesystem image from the official sources.
#
#   ./build.sh            run every step
#   ./build.sh STEP...    run some: check fetch compile rootfs image
#
# Steps can be rerun: finished downloads and extraction are kept in WORK.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/config.sh"

step_check() {
  local missing=()
  [ "$(uname -sm)" = "Linux x86_64" ] || { echo "needs a Linux x86_64 machine: the OpenHarmony toolchain is prebuilt for it" >&2; exit 1; }
  grep -q 'VERSION_ID="22.04"' /etc/os-release || echo "warning: only Ubuntu 22.04 is expected to work" >&2
  for tool in aria2c patch readelf python3 docker; do command -v "$tool" > /dev/null || missing+=("$tool"); done
  [ ${#missing[@]} -eq 0 ] || { echo "missing: ${missing[*]} (see README.md)" >&2; exit 1; }
  mkdir -p "$WORK"
  local free
  free=$(df --output=avail -BG "$WORK" | tail -n 1 | tr -dc 0-9)
  [ -d "$OHOS_ROOT" ] || [ "$free" -ge 300 ] || { echo "$WORK has ${free}GB free, needs 300GB; set WORK to another disk" >&2; exit 1; }
}

step_fetch() {
  local archive=$WORK/code-v$OHOS_VERSION.tar.gz
  [ ! -f "$WORK/.extracted-$OHOS_SHA256" ] || return 0
  mkdir -p "$WORK"
  aria2c -c -x 16 -s 16 -k 1M -d "$WORK" -o "$(basename "$archive")" "$OHOS_URL"
  echo "$OHOS_SHA256  $archive" | sha256sum -c -
  tar -xzf "$archive" -C "$WORK"
  touch "$WORK/.extracted-$OHOS_SHA256"
}

# apply PATCH DIR: skips a patch that is already applied.
apply() {
  if patch -d "$2" -p1 -N -f -s --dry-run < "$1" > /dev/null 2>&1; then
    patch -d "$2" -p1 -N < "$1"
  elif patch -d "$2" -p1 -R -f -s --dry-run < "$1" > /dev/null 2>&1; then
    echo "already applied: $(basename "$1")"
  else
    echo "does not apply: $1" >&2
    exit 1
  fi
}

step_compile() {
  python3 "$HERE/product.py" "$OHOS_ROOT" "$PRODUCT"
  # A container has no log daemon: musl would report that on stderr.
  apply "$HERE/patches/musl-quiet-hilog.patch" "$OHOS_ROOT/third_party/musl"
  # Only what the image holds. The prebuilt SDK does not build from a fresh
  # 7.0 tree, and test targets pull in a large dependency set.
  (cd "$OHOS_ROOT" && ./build.sh --product-name "$PRODUCT" --target-cpu arm64 \
    --no-prebuilt-sdk=true \
    --load-test-config=false \
    --gn-args runtime_core_enable_codegen=false \
    --build-target musl_install \
    --build-target libcpp_install \
    --build-target toybox \
    --build-target sh \
    --build-target libcrypto_shared \
    --build-target libssl_shared \
    --build-target shared_libz \
    --build-target libselinux \
    --build-target libpcre2)
}

step_image() {
  docker build --platform linux/arm64 -f "$HERE/Dockerfile" \
    --label org.opencontainers.image.source=https://github.com/OpenSlash/openharmony-rootfs \
    --label org.opencontainers.image.version="$OHOS_VERSION" \
    --label org.opencontainers.image.revision="$(git -C "$HERE" rev-parse HEAD 2> /dev/null || echo unknown)" \
    -t "$IMAGE:$TAG" "$ROOTFS"
}

[ $# -gt 0 ] || set -- check fetch compile rootfs image
for step in "$@"; do
  echo "== $step"
  case $step in
    check | fetch | compile | image) "step_$step" ;;
    rootfs) "$HERE/rootfs.sh" ;;
    *) sed -n '2,7p' "$0" >&2; exit 2 ;;
  esac
done
