# The build context is the assembled root filesystem, see build.sh.
FROM scratch
COPY . /
CMD ["/bin/sh"]
