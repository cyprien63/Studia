#!/usr/bin/env bash
# =============================================================================
# Studia — compilation complète de l'ISO live
# =============================================================================
# Ce script :
#   1. vérifie les dépendances ;
#   2. rend les fichiers de version (os-release, lsb-release, issue) ;
#   3. reconfigure live-build de façon déterministe ;
#   4. nettoie les anciennes étapes ;
#   5. construit l'ISO et la range dans dist/ avec son empreinte SHA-256.
#
# Il s'élève automatiquement en root avec sudo si nécessaire.
# =============================================================================

set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=scripts/lib/common.sh
source "$ROOT/scripts/lib/common.sh"
# shellcheck source=scripts/build.conf
source "$ROOT/scripts/build.conf"

ORIGINAL_ARGS=("$@")

CLEAN_MODE="$STUDIA_CLEAN_MODE"
CONFIGURE_ONLY=0
PRINT_CONFIG=0
VERBOSE=0

usage() {
  cat <<'EOF'
Studia — compilation de l'ISO live Debian + GNOME

Usage :
  ./compile.sh [options]

Options :
  -h, --help              Affiche cette aide.
  -V, --version           Affiche la version de Studia.
  --suite CODE            Distribution Debian (défaut : trixie).
  --arch ARCH             Architecture (défaut : amd64).
  --mirror URL            Miroir Debian principal.
  --security-mirror URL   Miroir Debian security.
  --output DIR            Dossier de sortie (défaut : dist/).
  --clean                 Nettoie chroot/binary/stages, garde le cache APT.
  --purge                 Nettoie tout, y compris le cache APT.
  --incremental           Ne nettoie pas (build incrémental, déconseillé).
  --configure-only        Configure et nettoie, puis s'arrête avant lb build.
  --print-config          Affiche la commande lb config complète et quitte.
  -v, --verbose           Sortie live-build plus détaillée.

Variables d'environnement principales :
  STUDIA_SUITE, STUDIA_ARCH, STUDIA_MIRROR,
  STUDIA_SECURITY_MIRROR, STUDIA_OUTPUT_DIR,
  STUDIA_CLEAN_MODE, STUDIA_BUILD_JOBS,
  STUDIA_SQUASHFS_COMPRESSION, STUDIA_SQUASHFS_LEVEL,
  STUDIA_BOOTAPPEND_LIVE,
  STUDIA_SOURCE_DATE_EPOCH

Exemples :
  ./compile.sh
  ./compile.sh --clean
  ./compile.sh --purge
  STUDIA_SUITE=bookworm ./compile.sh --clean
  ./compile.sh --configure-only && sudo lb build

La configuration centrale se trouve dans scripts/build.conf.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    -V|--version)
      cat "$ROOT/VERSION"
      exit 0
      ;;
    --suite)
      [ $# -ge 2 ] || die "L'option --suite attend une valeur."
      STUDIA_SUITE="$2"
      shift 2
      ;;
    --arch)
      [ $# -ge 2 ] || die "L'option --arch attend une valeur."
      STUDIA_ARCH="$2"
      shift 2
      ;;
    --mirror)
      [ $# -ge 2 ] || die "L'option --mirror attend une URL."
      STUDIA_MIRROR="$2"
      shift 2
      ;;
    --security-mirror)
      [ $# -ge 2 ] || die "L'option --security-mirror attend une URL."
      STUDIA_SECURITY_MIRROR="$2"
      shift 2
      ;;
    --output)
      [ $# -ge 2 ] || die "L'option --output attend un dossier."
      STUDIA_OUTPUT_DIR="$2"
      shift 2
      ;;
    --clean)
      CLEAN_MODE="all"
      shift
      ;;
    --purge)
      CLEAN_MODE="purge"
      shift
      ;;
    --incremental|--no-clean)
      CLEAN_MODE="none"
      shift
      ;;
    --configure-only)
      CONFIGURE_ONLY=1
      shift
      ;;
    --print-config)
      PRINT_CONFIG=1
      shift
      ;;
    -v|--verbose)
      VERBOSE=1
      shift
      ;;
    --)
      shift
      break
      ;;
    *)
      die "Option inconnue : $1 (voir --help)"
      ;;
  esac
done

# -----------------------------------------------------------------------------
# Version et validation
# -----------------------------------------------------------------------------
STUDIA_VERSION="${STUDIA_VERSION:-$(tr -d '[:space:]' < "$ROOT/VERSION")}"
[ -n "$STUDIA_VERSION" ] || die "Le fichier VERSION est vide."
[ -n "$STUDIA_SUITE" ] || die "STUDIA_SUITE est vide."
[ -n "$STUDIA_ARCH" ] || die "STUDIA_ARCH est vide."

if [ -z "$STUDIA_BUILD_JOBS" ]; then
  if command -v nproc >/dev/null 2>&1; then
    STUDIA_BUILD_JOBS="$(nproc)"
  elif command -v getconf >/dev/null 2>&1; then
    STUDIA_BUILD_JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf '1')"
  else
    STUDIA_BUILD_JOBS=1
  fi
fi

case "$STUDIA_BUILD_JOBS" in
  ''|*[!0-9]*) die "STUDIA_BUILD_JOBS doit être un entier positif." ;;
esac
[ "$STUDIA_BUILD_JOBS" -gt 0 ] || die "STUDIA_BUILD_JOBS doit être supérieur à zéro."

case "$CLEAN_MODE" in
  all|purge|none) ;;
  *) die "STUDIA_CLEAN_MODE invalide : '$CLEAN_MODE' (all, purge ou none)." ;;
esac

case "$STUDIA_ARCH" in
  amd64) ;;
  *) warn "L'architecture '$STUDIA_ARCH' n'est pas testée par ce dépôt (amd64 recommandé)." ;;
esac

case "$STUDIA_SUITE" in
  trixie|bookworm|forky|sid) ;;
  *) warn "Suite Debian inhabituelle : '$STUDIA_SUITE'. Vérifiez le miroir et les dépôts." ;;
esac

# -----------------------------------------------------------------------------
# Construction de la commande lb config
# -----------------------------------------------------------------------------
build_lb_config_args() {
  LB_CONFIG_ARGS=(
    --mode debian
    --distribution "$STUDIA_SUITE"
    --parent-distribution "$STUDIA_SUITE"
    --architecture "$STUDIA_ARCH"
    --binary-images iso-hybrid
    --bootloaders "$STUDIA_BOOTLOADERS"
    --uefi-secure-boot "$STUDIA_SECURE_BOOT"
    --image-name "$STUDIA_IMAGE_NAME"
    --iso-application "$STUDIA_ISO_APPLICATION"
    --iso-preparer "$STUDIA_ISO_PREPARER"
    --iso-publisher "$STUDIA_ISO_PUBLISHER"
    --iso-volume "$STUDIA_ISO_VOLUME"
    --bootappend-live "$STUDIA_BOOTAPPEND_LIVE"
    --bootappend-live-failsafe "$STUDIA_BOOTAPPEND_FAILSAFE"
    --archive-areas "$STUDIA_ARCHIVE_AREAS"
    --parent-archive-areas "$STUDIA_ARCHIVE_AREAS"
    --mirror-bootstrap "$STUDIA_MIRROR"
    --mirror-chroot "$STUDIA_MIRROR"
    --mirror-binary "$STUDIA_MIRROR"
    --mirror-chroot-security "$STUDIA_SECURITY_MIRROR"
    --mirror-binary-security "$STUDIA_SECURITY_MIRROR"
    --parent-mirror-chroot-security "$STUDIA_SECURITY_MIRROR"
    --parent-mirror-binary-security "$STUDIA_SECURITY_MIRROR"
    --security true
    --updates true
    --backports "$STUDIA_BACKPORTS"
    --apt-recommends "$STUDIA_APT_RECOMMENDS"
    --apt-source-archives false
    --apt-indices true
    --chroot-filesystem squashfs
    --chroot-squashfs-compression-type "$STUDIA_SQUASHFS_COMPRESSION"
    --chroot-squashfs-compression-level "$STUDIA_SQUASHFS_LEVEL"
    --compression none
    --checksums sha256
    --linux-flavours "$STUDIA_ARCH"
    --initramfs live-boot
    --initsystem systemd
    --system live
    --debian-installer none
    --firmware-chroot "$STUDIA_FIRMWARE_CHROOT"
    --firmware-binary "$STUDIA_FIRMWARE_BINARY"
    --source false
    --zsync false
  )

  if is_true "$STUDIA_IGNORE_SYSTEM_DEFAULTS"; then
    LB_CONFIG_ARGS+=(--ignore-system-defaults)
  fi

  if [ "$VERBOSE" -eq 1 ]; then
    LB_CONFIG_ARGS+=(--verbose)
  fi
}

build_lb_config_args

if [ "$PRINT_CONFIG" -eq 1 ]; then
  printf 'cd %q\n' "$ROOT"
  printf 'lb config'
  printf ' %q' "${LB_CONFIG_ARGS[@]}"
  printf '\n'
  exit 0
fi

# -----------------------------------------------------------------------------
# Élévation de privilèges
# -----------------------------------------------------------------------------
if [ "$(id -u)" -ne 0 ]; then
  need_cmd sudo || die "sudo est requis pour compiler l'ISO. Installez-le ou lancez ce script en root."
  log "Élévation des privilèges avec sudo…"
  exec sudo -E bash "$ROOT/compile.sh" "${ORIGINAL_ARGS[@]}"
fi

cd "$ROOT"
umask 022

# -----------------------------------------------------------------------------
# Journalisation
# -----------------------------------------------------------------------------
mkdir -p "$STUDIA_LOG_DIR" "$STUDIA_OUTPUT_DIR"
LOG_FILE="$STUDIA_LOG_DIR/build-$(date -u +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG_FILE") 2>&1

on_error() {
  local code=$?
  trap - ERR
  set +e
  printf '\n%s[erreur]%s La compilation a échoué (code %s).\n' "$C_RED" "$C_RESET" "$code" >&2
  if [ -n "${LOG_FILE:-}" ] && [ -f "$LOG_FILE" ]; then
    printf 'Journal complet : %s\n' "$LOG_FILE" >&2
    printf '\n--- 40 dernières lignes du journal ---\n' >&2
    tail -n 40 "$LOG_FILE" >&2
  fi
  printf '\nConsultez docs/depannage.md pour les causes fréquentes.\n' >&2
  exit "$code"
}
trap on_error ERR

START_SECONDS=$SECONDS
log "Studia $STUDIA_VERSION — Debian $STUDIA_SUITE / $STUDIA_ARCH"
log "Dossier du projet : $ROOT"
log "Journal : $LOG_FILE"

# -----------------------------------------------------------------------------
# Vérification des dépendances
# -----------------------------------------------------------------------------
log "Vérification des dépendances de build…"
missing=()
for spec in \
  "lb:live-build" \
  "debootstrap:debootstrap" \
  "xorriso:xorriso" \
  "mksquashfs:squashfs-tools" \
  "cpio:cpio" \
  "wget:wget" \
  "rsync:rsync" \
  "file:file" \
  "sed:sed" \
  "awk:awk" \
  "grep:grep" \
  "tee:coreutils"; do
  cmd="${spec%%:*}"
  pkg="${spec#*:}"
  if ! need_cmd "$cmd"; then
    missing+=("$pkg (commande : $cmd)")
  fi
done

if [ "${#missing[@]}" -gt 0 ]; then
  printf 'Dépendances manquantes :\n' >&2
  printf '  - %s\n' "${missing[@]}" >&2
  printf '\nInstallez-les avec la commande du README (section « Dépendances »).\n' >&2
  exit 1
fi

AVAILABLE_KB="$(df -Pk "$ROOT" | awk 'NR==2 {print $4}')"
if [ -n "${AVAILABLE_KB:-}" ] && [ "$AVAILABLE_KB" -lt 15000000 ]; then
  warn "Moins de 15 Gio libres sur le disque ; un build GNOME complet peut échouer."
  df -h "$ROOT" || true
fi

# -----------------------------------------------------------------------------
# Reproductibilité : horodatage commun
# -----------------------------------------------------------------------------
if [ -n "${STUDIA_SOURCE_DATE_EPOCH:-}" ]; then
  SOURCE_DATE_EPOCH="$STUDIA_SOURCE_DATE_EPOCH"
elif [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
  : # déjà fourni par l'environnement
elif git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  SOURCE_DATE_EPOCH="$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null || true)"
fi

if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
  SOURCE_DATE_EPOCH="$(stat -c %Y "$ROOT/VERSION" 2>/dev/null || date +%s)"
fi

export SOURCE_DATE_EPOCH
export TZ=UTC
export LC_ALL=C
log "SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH"

# -----------------------------------------------------------------------------
# Rendu des fichiers de version
# -----------------------------------------------------------------------------
log "Rendu des fichiers d'identité (os-release, lsb-release, issue)…"
mkdir -p "$ROOT/config/includes.chroot/etc"

render_template() {
  local src="$1"
  local dst="$2"
  [ -f "$src" ] || die "Template introuvable : $src"
  sed \
    -e "s|@STUDIA_NAME@|$STUDIA_NAME|g" \
    -e "s|@STUDIA_VERSION@|$STUDIA_VERSION|g" \
    -e "s|@STUDIA_SUITE@|$STUDIA_SUITE|g" \
    "$src" > "$dst.tmp"
  mv -f "$dst.tmp" "$dst"
  chmod 0644 "$dst"
}

render_template "$ROOT/templates/os-release.in"     "$ROOT/config/includes.chroot/etc/os-release"
render_template "$ROOT/templates/lsb-release.in"    "$ROOT/config/includes.chroot/etc/lsb-release"
render_template "$ROOT/templates/issue.in"          "$ROOT/config/includes.chroot/etc/issue"
render_template "$ROOT/templates/studia-version.in" "$ROOT/config/includes.chroot/etc/studia-version"

# -----------------------------------------------------------------------------
# Nettoyage des étapes précédentes
# -----------------------------------------------------------------------------
# lb clean invalide aussi l'étape « config » : le nettoyage doit donc précéder
# lb config, sinon lb build refuse ensuite de commencer les étapes suivantes.
case "$CLEAN_MODE" in
  purge)
    log "Nettoyage complet (cache APT inclus)…"
    lb clean --purge
    ;;
  all)
    log "Nettoyage du chroot, du binaire et des étapes (cache APT conservé)…"
    lb clean --all
    ;;
  none)
    warn "Build incrémental demandé : les changements de paquets/includes peuvent être ignorés."
    ;;
esac

# -----------------------------------------------------------------------------
# Reconfiguration déterministe de live-build
# -----------------------------------------------------------------------------
log "Nettoyage des anciens fichiers de configuration générés…"
rm -f \
  "$ROOT/config/binary" \
  "$ROOT/config/bootstrap" \
  "$ROOT/config/chroot" \
  "$ROOT/config/common" \
  "$ROOT/config/source" \
  "$ROOT/config/package-lists/live.list.chroot"
rm -rf "$ROOT/config/hooks/normal"
# Supprime les liens symboliques vers les hooks par défaut, conserve nos hooks.
if [ -d "$ROOT/config/hooks/live" ]; then
  find "$ROOT/config/hooks/live" -maxdepth 1 -type l -delete
fi

log "Configuration de live-build…"
lb config "${LB_CONFIG_ARGS[@]}"

if [ "$CONFIGURE_ONLY" -eq 1 ]; then
  success "Configuration prête (build non lancé)."
  printf 'Pour compiler manuellement : cd %q && sudo lb build\n' "$ROOT"
  trap - ERR
  exit 0
fi

# -----------------------------------------------------------------------------
# Compilation
# -----------------------------------------------------------------------------
log "Compilation de l'ISO (20 à 60 minutes selon la machine)…"
case " ${MKSQUASHFS_OPTIONS:-} " in
  *" -processors "*) ;;
  *)
    MKSQUASHFS_OPTIONS="${MKSQUASHFS_OPTIONS:+${MKSQUASHFS_OPTIONS} }-processors ${STUDIA_BUILD_JOBS}"
    export MKSQUASHFS_OPTIONS
    ;;
esac
log "SquashFS : $STUDIA_SQUASHFS_COMPRESSION niveau $STUDIA_SQUASHFS_LEVEL, $STUDIA_BUILD_JOBS processeurs."
LB_BUILD_ARGS=()
if [ "$VERBOSE" -eq 1 ]; then
  LB_BUILD_ARGS+=(--verbose)
fi
lb build "${LB_BUILD_ARGS[@]}"

# -----------------------------------------------------------------------------
# Rangement des artefacts
# -----------------------------------------------------------------------------
ISO_SRC="$ROOT/${STUDIA_IMAGE_NAME}-${STUDIA_ARCH}.hybrid.iso"
if [ ! -f "$ISO_SRC" ]; then
  ISO_SRC="$ROOT/${STUDIA_IMAGE_NAME}-${STUDIA_ARCH}.iso"
fi
[ -f "$ISO_SRC" ] || die "Build terminé mais aucune ISO trouvée dans $ROOT."

BASE_NAME="${STUDIA_IMAGE_NAME}-${STUDIA_VERSION}-${STUDIA_ARCH}"
ISO_DEST="$STUDIA_OUTPUT_DIR/${BASE_NAME}.iso"

log "Copie de l'ISO vers $ISO_DEST…"
mv -f "$ISO_SRC" "$ISO_DEST"
chmod 0644 "$ISO_DEST"

for ext in contents files packages size; do
  sidecar="$ROOT/${STUDIA_IMAGE_NAME}-${STUDIA_ARCH}.${ext}"
  if [ -f "$sidecar" ]; then
    mv -f "$sidecar" "$STUDIA_OUTPUT_DIR/${BASE_NAME}.${ext}"
  fi
done

log "Calcul de l'empreinte SHA-256…"
(
  cd "$STUDIA_OUTPUT_DIR"
  sha256sum "$(basename "$ISO_DEST")" > "${BASE_NAME}.iso.sha256"
)

ln -sfn "$(basename "$ISO_DEST")" "$STUDIA_OUTPUT_DIR/${STUDIA_IMAGE_NAME}-latest.iso"

# Rendre les artefacts au lanceur non-root.
if [ -n "${SUDO_UID:-}" ] && [ -n "${SUDO_GID:-}" ]; then
  chown -R "$SUDO_UID:$SUDO_GID" "$STUDIA_OUTPUT_DIR" "$STUDIA_LOG_DIR" 2>/dev/null || true
fi

trap - ERR
ELAPSED=$((SECONDS - START_SECONDS))

printf '\n'
success "ISO Studia compilée en ${ELAPSED}s"
printf '  ISO      : %s\n' "$ISO_DEST"
printf '  Taille   : %s\n' "$(du -h "$ISO_DEST" | cut -f1)"
printf '  SHA-256  : %s\n' "$(cut -d' ' -f1 "$STUDIA_OUTPUT_DIR/${BASE_NAME}.iso.sha256")"
printf '  Lien     : %s\n' "$STUDIA_OUTPUT_DIR/${STUDIA_IMAGE_NAME}-latest.iso"
printf '  Journal  : %s\n' "$LOG_FILE"
printf '\nTest rapide : ./run.sh\n'
