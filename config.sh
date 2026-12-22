# The OpenHarmony release the image is built from. The checksum is the one
# published next to the archive (.sha256); update both together.
OHOS_VERSION=7.0-Release
OHOS_SHA256=72618cebc99dbfa95f1b54cfcb664811f6decedf7717835cc4ffaeb8080348c2
OHOS_URL=https://repo.huaweicloud.com/openharmony/os/$OHOS_VERSION/code-v$OHOS_VERSION.tar.gz

IMAGE=${IMAGE:-ghcr.io/openslash/openharmony-rootfs}
TAG=${TAG:-${OHOS_VERSION%-Release}}

# Sources, build output and the root filesystem; needs about 300 GB.
WORK=${WORK:-$HERE/work}
OHOS_ROOT=$WORK/OpenHarmony-v$OHOS_VERSION/OpenHarmony
ROOTFS=$WORK/rootfs
PRODUCT=openslash_rootfs
