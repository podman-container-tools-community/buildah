# syntax=docker/dockerfile:1

# The static release binary with its runtime helpers from Alpine, configured like
# upstream's quay.io/buildah/stable image. Built by hack/build-image.sh from a context of
# linux/<arch>/<binary> and packaging/image/.
# Pinned by version and index digest so image builds stay reproducible; Renovate bumps it
# (both FROM lines name the same image).
FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e AS base

# Everything that has to run happens here, on the build host's platform, so no emulation
# is needed: apk installs the target architecture's packages into a copy of the target's
# file system, without their scripts (only fuse-overlayfs has one, a modprobe). Only what
# changed ends up in /delta, so the final image adds one layer on top of Alpine's.
FROM --platform=$BUILDPLATFORM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e AS delta
ARG TARGETARCH
# Alpine 3.25 ships netavark 2, which upstream supports only with Buildah 1.44 and
# newer: true takes netavark 1.17 from Alpine 3.24 for older releases. 3.24's community
# repository gets no more updates, but 1.17 is upstream's last 1.x anyway.
ARG NETAVARK_1=""
SHELL ["/bin/ash", "-euo", "pipefail", "-c"]
# Versions come from the Alpine release the base image pins; apk cannot pin older ones,
# because the repositories only keep the newest.
# hadolint ignore=DL3018
RUN apk add --no-cache findutils tar
COPY --from=base / /rootfs/
# hadolint ignore=DL3018
RUN <<EOF
case "${TARGETARCH}" in
  amd64) arch=x86_64 ;;
  arm64) arch=aarch64 ;;
  *) echo "unsupported architecture ${TARGETARCH}" >&2; exit 1 ;;
esac
touch /marker
netavark=netavark
if [ "${NETAVARK_1}" = true ]; then
  echo "@v3.24 https://dl-cdn.alpinelinux.org/alpine/v3.24/community" >> /rootfs/etc/apk/repositories
  netavark=netavark@v3.24
fi
# git: build contexts from Git URLs. shadow-subids: newuidmap and newgidmap (file
# capabilities) for rootless. fuse-overlayfs: rootless overlay where the kernel's is not
# allowed. netavark: recent buildah releases refuse to create containers without it, even
# with host networking, which the image uses by default (packaging/image/containers.conf).
# crun: OCI runtime for --isolation oci; chroot stays the default (BUILDAH_ISOLATION).
# curl, tzdata: scripts written for upstream's Fedora-based image.
apk --root /rootfs --arch "${arch}" --no-cache --no-scripts add \
  git shadow-subids fuse-overlayfs "${netavark}" crun curl tzdata

# Unprivileged user for rootless builds, with its own storage volume. The subordinate ID
# ranges are upstream's: they stay below 65536, so they also fit into a container that
# only has 65536 IDs mapped (rootless Docker or podman, user namespace remapping).
echo 'build:x:1000:1000:build:/home/build:/bin/sh' >> /rootfs/etc/passwd
echo 'build:x:1000:' >> /rootfs/etc/group
echo 'build:!::0:::::' >> /rootfs/etc/shadow
printf 'root:1:65535\nbuild:1:999\nbuild:1001:64535\n' | tee -a /rootfs/etc/subuid >> /rootfs/etc/subgid
mkdir -p /rootfs/home/build/.local/share/containers /rootfs/home/build/.config/containers
chown -R 1000:1000 /rootfs/home/build

# Empty additional image store, as in upstream's image, for a read-only store mounted
# at /var/lib/shared (storage.conf).
for store in overlay vfs; do
  mkdir -p "/rootfs/var/lib/shared/${store}-images" "/rootfs/var/lib/shared/${store}-layers"
  touch "/rootfs/var/lib/shared/${store}-images/images.lock" "/rootfs/var/lib/shared/${store}-layers/layers.lock"
done

# ctime cannot be preserved, so -cnewer finds exactly what the steps above wrote.
mkdir /delta
find /rootfs -mindepth 1 -cnewer /marker -printf '%P\0' |
  tar -C /rootfs --null --no-recursion --xattrs --xattrs-include='security.*' -T - -cf - |
  tar -C /delta --xattrs --xattrs-include='security.*' -xpf -
EOF

FROM base
ARG TARGETPLATFORM
ENV BUILDAH_ISOLATION=chroot
# Podman reads this label and runs the container with exactly these capabilities, the
# ones chroot isolation needs; same list as upstream's image.
LABEL io.containers.capabilities="CHOWN,DAC_OVERRIDE,FOWNER,FSETID,KILL,NET_BIND_SERVICE,SETFCAP,SETGID,SETPCAP,SETUID,SYS_CHROOT"
COPY --from=delta /delta/ /
COPY packaging/image/policy.json packaging/image/containers.conf \
  packaging/image/registries.conf packaging/image/storage.conf /etc/containers/
COPY --chown=1000:1000 packaging/image/storage-rootless.conf /home/build/.config/containers/storage.conf
COPY $TARGETPLATFORM/buildah /usr/bin/buildah
# The C libraries in buildah, for the image SBOM (hack/generate-sbom.sh)
COPY sbom/$TARGETPLATFORM/ /usr/share/sbom/buildah/
# Storage and buildah's temporary overlays (build context) need a file system that is
# not the image's overlay.
VOLUME ["/var/lib/containers", "/var/tmp", "/home/build/.local/share/containers"]
# No entrypoint, like upstream's image: `docker run <image> buildah ...` and CI systems
# that run a shell script in the image both work.
CMD ["/bin/sh"]
