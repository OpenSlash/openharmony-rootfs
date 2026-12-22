#!/bin/bash
# Assembles WORK/rootfs from the OpenHarmony build output, and checks that no
# symlink dangles and that every library a binary needs is in it.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/config.sh"

out=$OHOS_ROOT/out/rk3568
musl=$out/obj/build/common/musl

rm -rf "$ROOTFS"
mkdir -p "$ROOTFS"/{bin,lib,lib64/platformsdk,lib64/chipset-sdk-sp,etc,dev,proc,sys,mnt,opt,tmp,root,usr}
chmod 1777 "$ROOTFS/tmp"
chmod 700 "$ROOTFS/root"

# Shell and command-line tools. The applet list is the one the real system
# image uses; restorecon needs an SELinux policy.
cp "$out/thirdparty/mksh/sh" "$ROOTFS/bin/sh"
cp "$out/thirdparty/toybox/toybox" "$ROOTFS/bin/toybox"
awk -F'"' '/symlink_target_name = \[/ { list = 1; next } list && /\]/ { exit }
  list && NF == 3 && $2 !~ /\// && $2 != "restorecon" { print $2 }' \
  "$OHOS_ROOT/third_party/toybox/BUILD.gn" | sort -u > "$WORK/applets"
[ "$(wc -l < "$WORK/applets")" -gt 50 ] || { echo "toybox applet list not found in BUILD.gn" >&2; exit 1; }
while read -r applet; do
  [ -e "$ROOTFS/bin/$applet" ] || ln -s toybox "$ROOTFS/bin/$applet"
done < "$WORK/applets"

# musl: loader (also libc.so) and its library search configuration.
cp "$(find "$musl" -name ld-musl-aarch64.so.1 -print -quit)" "$ROOTFS/lib/ld-musl-aarch64.so.1"
ln -s ../lib/ld-musl-aarch64.so.1 "$ROOTFS/lib64/libc.so"
cp "$(find "$musl" -maxdepth 1 -name 'ld-musl-*.path' -print -quit)" "$ROOTFS/etc/ld-musl-aarch64.path"
cp "$out/obj/third_party/musl/third_party/musl/config/ld-musl-namespace-aarch64.ini" "$ROOTFS/etc/"

# Libraries toybox needs, where a device keeps them, and libc++ for C++ tests.
cp "$out/thirdparty/openssl/libcrypto_openssl.z.so" "$out/thirdparty/openssl/libssl_openssl.z.so" \
  "$out/thirdparty/zlib/libshared_libz.z.so" "$ROOTFS/lib64/platformsdk/"
cp "$out/thirdparty/selinux/libselinux.z.so" "$out/thirdparty/pcre2/libpcre2.z.so" "$ROOTFS/lib64/chipset-sdk-sp/"
ln -s ../chipset-sdk-sp/libselinux.z.so ../chipset-sdk-sp/libpcre2.z.so "$ROOTFS/lib64/platformsdk/"
cp "$musl/prebuilts/clang/ohos/linux-x86_64/llvm/lib/aarch64-linux-ohos/libc++.so" "$ROOTFS/lib64/chipset-sdk-sp/"
cp "$out/obj/build/common/libcpp/prebuilts/clang/ohos/linux-x86_64/libcxx-ndk/lib/aarch64-linux-ohos/libc++_shared.so" "$ROOTFS/lib64/"

ln -s ../bin ../lib ../lib64 "$ROOTFS/usr/"
echo "root:x:0:0:root:/root:/bin/sh" > "$ROOTFS/etc/passwd"
echo "root:x:0:" > "$ROOTFS/etc/group"
python3 "$HERE/notice.py" "$OHOS_ROOT" > "$ROOTFS/etc/NOTICE.txt"

failed=0
while read -r link; do
  [ -e "$link" ] || { echo "dangling symlink: ${link#"$ROOTFS"}" >&2; failed=1; }
done < <(find "$ROOTFS" -type l)
while read -r file; do
  for lib in $(readelf -d "$file" 2> /dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
    [ -n "$(find "$ROOTFS/lib" "$ROOTFS/lib64" -name "$lib" -print -quit)" ] ||
      { echo "${file#"$ROOTFS"} needs $lib, which is not in the image" >&2; failed=1; }
  done
done < <(find "$ROOTFS/bin" "$ROOTFS/lib" "$ROOTFS/lib64" -type f)
[ "$failed" = 0 ] || exit 1

(cd "$ROOTFS" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$WORK/rootfs.sha256"
du -sh "$ROOTFS"
