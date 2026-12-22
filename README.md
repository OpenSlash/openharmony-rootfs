# openharmony-rootfs

A minimal arm64 [OpenHarmony](https://www.openharmony.cn) root filesystem as a container image:
its musl, `sh` and toybox, built from the official release sources. It runs command-line programs
and libraries built for OpenHarmony on an ordinary arm64 Linux machine, so
[openharmony-go](https://github.com/OpenSlash/openharmony-go) can run its tests in CI.

It is OpenHarmony's userland on the host's Linux kernel. It is not HarmonyOS: the application
sandbox, system services and the device kernel are missing, so a release still needs a test on a
device.

## Build

Needs an x86_64 Ubuntu 22.04 machine with Docker, 300 GB of free disk and time: the source archive
alone is a 77 GB download.

```sh
sudo apt update
sudo apt install -y \
    bison ccache default-jdk flex gcc-arm-linux-gnueabi gcc-arm-none-eabi \
    genext2fs liblz4-tool libssl-dev libtinfo5 libtool mtd-utils mtools \
    openssl pkg-config python-is-python3 ruby scons u-boot-tools \
    unzip zip aria2 cmake autoconf git patch binutils

./build.sh                      # or WORK=/big/disk ./build.sh
```

The steps are `check`, `fetch`, `compile`, `rootfs` and `image`. After a failure, continue with the
ones that are left, for example `./build.sh compile rootfs image`; an interrupted download resumes.
`WORK/rootfs.sha256` lists every file in the image.

## Test and publish

```sh
docker run --privileged --rm tonistiigi/binfmt --install arm64   # once, on x86_64
./test.sh

docker login ghcr.io            # a token with write:packages
docker push ghcr.io/openslash/openharmony-rootfs:7.0
```

`docker push` prints the image digest. Users should pin it, `openharmony-rootfs@sha256:...`,
because a tag can move.

## Update to a new OpenHarmony release

Change `OHOS_VERSION` and `OHOS_SHA256` in `config.sh`; the checksum is published as
`code-v<version>.tar.gz.sha256` next to the archive. The build stops if a patch no longer applies
or a binary needs a library that is not in the image.

## How it works

- `product.py` derives the product from the release's own `rk3568` one, switched to arm64 and
  without the board's firmware and drivers.
- `patches/` holds the only source change: musl no longer complains on stderr that a container has
  no log daemon.
- `rootfs.sh` puts the build output together and fails on a dangling symlink or a missing library.
- `notice.py` collects the licenses of the software in the image from the sources into
  `/etc/NOTICE.txt`.

## License

The files in this repository are under the [MIT license](LICENSE), except
[`licenses/libcxx.txt`](licenses/libcxx.txt) and the patched musl code, which keep their own. So
does the software in the image, see its `/etc/NOTICE.txt`.
