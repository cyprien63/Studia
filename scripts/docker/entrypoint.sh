#!/usr/bin/env bash
# =============================================================================
# Studia — point d'entrée du conteneur de build lancé par compil.bat
# =============================================================================
# Le dépôt Windows est monté sur /workspace. Les sources sont copiées dans
# /build, sur le système de fichiers Linux du conteneur, pour trois raisons :
#   - un montage Windows est lent pour les milliers de fichiers du chroot ;
#   - Windows ne gère pas toujours les liens symboliques créés par compile.sh
#     (dist/studia-latest.iso) ;
#   - la copie de travail Windows peut être en CRLF (core.autocrlf=true), ce
#     qui casse les scripts shell et certains fichiers lus par live-build.
# Les artefacts finaux sont ensuite recopiés dans /workspace/dist et
# /workspace/logs, donc restent accessibles depuis l'hôte Windows.
# =============================================================================

set -Eeuo pipefail

SRC_DIR="/workspace"
BUILD_DIR="/build"

die() {
  printf '[erreur] %s\n' "$*" >&2
  exit 1
}

warn() {
  printf '[avertissement] %s\n' "$*" >&2
}

log() {
  printf '\n==> %s\n' "$*"
}

[ -d "$SRC_DIR" ] || die "Le dépôt n'est pas monté sur $SRC_DIR."
[ -f "$SRC_DIR/compile.sh" ] || die "compile.sh est introuvable dans $SRC_DIR."

# compil.bat transmet toujours ./compile.sh et les arguments. Ce bloc rend aussi
# l'image utilisable directement avec « docker run … --clean ».
if [ "$#" -eq 0 ]; then
  set -- ./compile.sh
else
  case "$1" in
    -*) set -- ./compile.sh "$@" ;;
  esac
fi

log "Copie des sources vers $BUILD_DIR…"
mkdir -p "$BUILD_DIR"
rsync -a --delete \
  --exclude '/.git/' \
  --exclude '/auto/' \
  --exclude '/binary/' \
  --exclude '/cache/' \
  --exclude '/chroot/' \
  --exclude '/dist/' \
  --exclude '/local/' \
  --exclude '/logs/' \
  --exclude '/source/' \
  --exclude '/.build/' \
  --exclude '/*.iso' \
  --exclude '/*.img' \
  --exclude '/*.qcow2' \
  --exclude '/*.squashfs' \
  --exclude '/*.sha256' \
  "$SRC_DIR/" "$BUILD_DIR/"

# dist/ est exclu de la copie des sources : purge du volume les artefacts
# supprimés sur l'hôte, sans recopier les ISO présentes côté Windows.
if [ -d "$BUILD_DIR/dist" ]; then
  if [ -d "$SRC_DIR/dist" ]; then
    rsync -a --delete --existing --ignore-existing "$SRC_DIR/dist/" "$BUILD_DIR/dist/"
  else
    rm -rf -- "$BUILD_DIR/dist"
  fi
fi

log "Normalisation des fins de ligne (CRLF → LF)…"
# grep -I ignore les binaires ; sed ne touche que les fichiers texte.
while IFS= read -r -d '' file; do
  if grep -Iq . "$file"; then
    sed -i 's/\r$//' "$file"
  fi
done < <(
  find "$BUILD_DIR" \
    -type d \( \
      -path "$BUILD_DIR/auto" -o \
      -path "$BUILD_DIR/binary" -o \
      -path "$BUILD_DIR/cache" -o \
      -path "$BUILD_DIR/chroot" -o \
      -path "$BUILD_DIR/dist" -o \
      -path "$BUILD_DIR/local" -o \
      -path "$BUILD_DIR/logs" -o \
      -path "$BUILD_DIR/source" -o \
      -path "$BUILD_DIR/.build" \
    \) -prune -o \
    -type f -print0
)

# Les bits exécutables ne sont pas toujours conservés par un montage Windows.
chmod 0755 "$BUILD_DIR/compile.sh" "$BUILD_DIR/run.sh" 2>/dev/null || true
chmod 0755 "$BUILD_DIR"/config/hooks/live/*.hook.chroot 2>/dev/null || true
chmod 0755 "$BUILD_DIR/config/includes.chroot/usr/local/bin/studia-info" 2>/dev/null || true

cd "$BUILD_DIR"

log "Exécution de : $*"
set +e
"$@"
build_status=$?
set -e

# Recopie des artefacts. --no-preserve=ownership évite les erreurs de chown
# sur les systèmes de fichiers montés depuis Windows.
copy_back() {
  local src="$1"
  local dst="$2"
  local label="$3"
  [ -d "$src" ] || return 0
  mkdir -p "$dst"
  if ! cp -a --no-preserve=ownership "$src/." "$dst/" 2>"$BUILD_DIR/cp-$label.err"; then
    warn "La copie de $label est incomplète (voir le détail ci-dessous)."
    sed -n '1,5p' "$BUILD_DIR/cp-$label.err" >&2 || true
  fi
  rm -f "$BUILD_DIR/cp-$label.err"
}

log "Copie des artefacts vers le dépôt Windows…"
copy_back "$BUILD_DIR/dist" "$SRC_DIR/dist" "dist"
copy_back "$BUILD_DIR/logs" "$SRC_DIR/logs" "logs"

# Le lien symbolique n'est pas toujours supporté sur les montages Windows.
if [ -e "$BUILD_DIR/dist/studia-latest.iso" ] && [ ! -e "$SRC_DIR/dist/studia-latest.iso" ]; then
  warn "Le lien dist/studia-latest.iso n'a pas pu être copié sur Windows ; utilisez l'ISO versionnée."
fi

exit "$build_status"
