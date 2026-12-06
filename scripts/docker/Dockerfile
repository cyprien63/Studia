# =============================================================================
# Studia — image Linux de compilation pour compil.bat
# =============================================================================
# Cette image fournit live-build et tous les outils nécessaires pour produire
# l'ISO Studia depuis Windows, sans installer de paquets sur l'hôte.
# Elle est construite automatiquement par compil.bat.
# =============================================================================
FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=UTC

# Dépendances de live-build et de la fabrication de l'ISO hybride BIOS + UEFI.
# Les paquets sont installés sans Recommends pour garder l'image légère.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bc \
      bzip2 \
      ca-certificates \
      cpio \
      curl \
      debootstrap \
      dosfstools \
      e2fsprogs \
      fakeroot \
      file \
      findutils \
      gdisk \
      gettext-base \
      git \
      gnupg \
      grub-efi-amd64-bin \
      grub-pc-bin \
      isolinux \
      live-build \
      make \
      mtools \
      parted \
      rsync \
      squashfs-tools \
      syslinux \
      syslinux-common \
      syslinux-utils \
      unzip \
      wget \
      xorriso \
      xz-utils \
      zip \
      zstd \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# Le script d'entrée est versionné dans le dépôt ; on normalise ses fins de
# ligne au cas où la copie de travail Windows serait en CRLF.
COPY entrypoint.sh /usr/local/bin/studia-entrypoint
RUN sed -i 's/\r$//' /usr/local/bin/studia-entrypoint \
 && chmod 0755 /usr/local/bin/studia-entrypoint

WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/studia-entrypoint"]
CMD ["./compile.sh"]
