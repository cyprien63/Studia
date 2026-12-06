#!/usr/bin/env bash
# =============================================================================
# Studia — lancement de l'ISO dans QEMU
# =============================================================================
# Détecte automatiquement la dernière ISO de dist/, active KVM si disponible,
# choisit UEFI (OVMF) ou BIOS, et permet d'ajouter un disque qcow2.
# Ne jamais exécuter ce script avec sudo.
# =============================================================================

set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=scripts/lib/common.sh
source "$ROOT/scripts/lib/common.sh"
# shellcheck source=scripts/build.conf
source "$ROOT/scripts/build.conf"

ISO=""
RAM=""
CPUS=""
DISK=""
DISK_SIZE="20G"
FIRMWARE="auto"          # auto | uefi | bios
DISPLAY_MODE="gtk"       # gtk | sdl | spice | none
GL=0
AUDIO=0
SNAPSHOT=0
PERSIST_NVRAM=0
NO_KVM=0
EXTRA=()

usage() {
  cat <<'EOF'
Studia — lancement de l'ISO live dans QEMU

Usage :
  ./run.sh [options] [ISO]

Sans argument, la dernière ISO de dist/ est utilisée.

Options :
  -h, --help              Affiche cette aide.
  --iso CHEMIN            ISO à démarrer (ou dossier contenant des ISO).
  --ram MIO               Mémoire vive en Mio (défaut : 4096, ou 2048 si RAM faible).
  --cpus N                Nombre de vCPU (défaut : min(nproc, 4), au moins 2).
  --disk [CHEMIN]         Ajoute un disque qcow2 (défaut : dist/studia.qcow2).
  --disk-size TAILLE      Taille du disque créé (défaut : 20G).
  --uefi                  Force le démarrage UEFI (OVMF requis).
  --bios                  Force le démarrage BIOS (Legacy).
  --gl                    Active l'accélération graphique virtio + OpenGL.
  --display MODE          Affichage : gtk (défaut), sdl, spice, none.
  --headless              Raccourci pour --display none (console série).
  --audio                 Active la sortie audio (PulseAudio/PipeWire).
  --snapshot              Toutes les écritures sont jetées après extinction.
  --persist               Conserve les variables UEFI entre les lancements.
  --no-kvm                Désactive KVM (mode émulation TCG, plus lent).
  --                      Passe les arguments suivants directement à QEMU.

Exemples :
  ./run.sh
  ./run.sh --uefi --disk
  ./run.sh --ram 6144 --cpus 4 --gl
  ./run.sh dist/studia-0.3.0-amd64.iso
  ./run.sh --headless -- -serial file:serial.log
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --iso)
      [ $# -ge 2 ] || die "L'option --iso attend un chemin."
      ISO="$2"
      shift 2
      ;;
    --ram)
      [ $# -ge 2 ] || die "L'option --ram attend une valeur en Mio."
      RAM="$2"
      shift 2
      ;;
    --cpus)
      [ $# -ge 2 ] || die "L'option --cpus attend un nombre."
      CPUS="$2"
      shift 2
      ;;
    --disk)
      if [ $# -ge 2 ] && [ "${2#-}" = "$2" ]; then
        DISK="$2"
        shift 2
      else
        DISK="$STUDIA_OUTPUT_DIR/studia.qcow2"
        shift
      fi
      ;;
    --disk-size)
      [ $# -ge 2 ] || die "L'option --disk-size attend une taille (ex. 20G)."
      DISK_SIZE="$2"
      shift 2
      ;;
    --uefi)
      FIRMWARE="uefi"
      shift
      ;;
    --bios)
      FIRMWARE="bios"
      shift
      ;;
    --gl)
      GL=1
      shift
      ;;
    --display)
      [ $# -ge 2 ] || die "L'option --display attend un mode."
      DISPLAY_MODE="$2"
      shift 2
      ;;
    --headless)
      DISPLAY_MODE="none"
      shift
      ;;
    --audio)
      AUDIO=1
      shift
      ;;
    --snapshot)
      SNAPSHOT=1
      shift
      ;;
    --persist)
      PERSIST_NVRAM=1
      shift
      ;;
    --no-kvm)
      NO_KVM=1
      shift
      ;;
    --)
      shift
      EXTRA=("$@")
      break
      ;;
    -*)
      die "Option inconnue : $1 (voir --help)"
      ;;
    *)
      [ -z "$ISO" ] || die "Argument inattendu : $1"
      ISO="$1"
      shift
      ;;
  esac
done

# -----------------------------------------------------------------------------
# Vérifications de l'hôte
# -----------------------------------------------------------------------------
if [ "$(id -u)" -eq 0 ]; then
  die "Ne lancez pas QEMU en root. Utilisez ./run.sh avec votre compte utilisateur."
fi

need_cmd qemu-system-x86_64 || die "qemu-system-x86_64 est absent. Installez qemu-system-x86 (voir README.md)."

case "$DISPLAY_MODE" in
  gtk|sdl|spice|none) ;;
  *) die "Mode d'affichage invalide : '$DISPLAY_MODE' (gtk, sdl, spice, none)." ;;
esac

if [ "$GL" -eq 1 ] && [ "$DISPLAY_MODE" = "none" ]; then
  die "--gl est incompatible avec --headless/--display none."
fi

if [ -n "$RAM" ] && ! [[ "$RAM" =~ ^[0-9]+$ ]]; then
  die "--ram doit être un entier en Mio (ex. 4096)."
fi
if [ -n "$CPUS" ] && ! [[ "$CPUS" =~ ^[0-9]+$ ]]; then
  die "--cpus doit être un entier (ex. 4)."
fi

# -----------------------------------------------------------------------------
# Résolution de l'ISO
# -----------------------------------------------------------------------------
if [ -z "$ISO" ]; then
  ISO="$(find_latest_iso "$STUDIA_OUTPUT_DIR" || true)"
  if [ -z "$ISO" ]; then
    ISO="$(find_latest_iso "$ROOT" || true)"
  fi
fi

if [ -z "$ISO" ]; then
  die "Aucune ISO trouvée. Compilez d'abord avec ./compile.sh ou indiquez --iso CHEMIN."
fi

if [ -d "$ISO" ]; then
  ISO="$(find_latest_iso "$ISO" || true)"
  [ -n "$ISO" ] || die "Aucune ISO dans ce dossier."
fi

[ -f "$ISO" ] || die "ISO introuvable : $ISO"
[ -r "$ISO" ] || die "ISO illisible : $ISO"

# -----------------------------------------------------------------------------
# Dimensionnement automatique
# -----------------------------------------------------------------------------
if [ -z "$RAM" ]; then
  mem_mb="$(awk '/^MemTotal:/ {printf "%d", $2 / 1024}' /proc/meminfo 2>/dev/null || echo 4096)"
  if [ "${mem_mb:-0}" -ge 8192 ]; then
    RAM=4096
  elif [ "${mem_mb:-0}" -ge 4096 ]; then
    RAM=2048
  else
    RAM=1536
  fi
fi

if [ -z "$CPUS" ]; then
  host_cpus="$(nproc 2>/dev/null || echo 2)"
  CPUS="$host_cpus"
  [ "$CPUS" -gt 4 ] && CPUS=4
  [ "$CPUS" -lt 2 ] && CPUS=2
fi

if [ "$RAM" -lt 1024 ]; then
  warn "Moins de 1024 Mio : GNOME risque de ne pas démarrer correctement."
fi

# -----------------------------------------------------------------------------
# KVM
# -----------------------------------------------------------------------------
KVM=0
if [ "$NO_KVM" -eq 0 ]; then
  if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    KVM=1
  elif [ -e /dev/kvm ]; then
    warn "/dev/kvm existe mais n'est pas accessible. Ajoutez votre compte au groupe kvm puis reconnectez-vous."
  fi
fi

if [ "$KVM" -eq 1 ]; then
  MACHINE="q35,accel=kvm"
  CPU_MODEL="host"
  ACCEL_LABEL="KVM"
else
  MACHINE="q35,accel=tcg"
  CPU_MODEL="max"
  ACCEL_LABEL="TCG (émulation, plus lent)"
  warn "KVM indisponible : utilisation de TCG. Le démarrage sera nettement plus lent."
fi

# -----------------------------------------------------------------------------
# Firmware UEFI / BIOS
# -----------------------------------------------------------------------------
OVMF_CODE=""
OVMF_VARS=""

find_ovmf() {
  local pair code vars
  for pair in \
    "/usr/share/OVMF/OVMF_CODE_4M.fd:/usr/share/OVMF/OVMF_VARS_4M.fd" \
    "/usr/share/OVMF/OVMF_CODE.fd:/usr/share/OVMF/OVMF_VARS.fd" \
    "/usr/share/edk2/ovmf/OVMF_CODE.fd:/usr/share/edk2/ovmf/OVMF_VARS.fd" \
    "/usr/share/edk2/x64/OVMF_CODE.fd:/usr/share/edk2/x64/OVMF_VARS.fd" \
    "/usr/share/qemu/OVMF_CODE.fd:/usr/share/qemu/OVMF_VARS.fd" \
    "/usr/share/ovmf/OVMF_CODE.fd:/usr/share/ovmf/OVMF_VARS.fd"; do
    code="${pair%%:*}"
    vars="${pair#*:}"
    if [ -f "$code" ] && [ -f "$vars" ]; then
      OVMF_CODE="$code"
      OVMF_VARS="$vars"
      return 0
    fi
  done
  for code in /usr/share/ovmf/OVMF.fd /usr/share/qemu/OVMF.fd /usr/share/OVMF/OVMF.fd; do
    if [ -f "$code" ]; then
      OVMF_CODE="$code"
      OVMF_VARS=""
      return 0
    fi
  done
  return 1
}

if find_ovmf; then
  OVMF_AVAILABLE=1
else
  OVMF_AVAILABLE=0
fi

if [ "$FIRMWARE" = "auto" ]; then
  if [ "$OVMF_AVAILABLE" -eq 1 ]; then
    FIRMWARE="uefi"
  else
    FIRMWARE="bios"
  fi
fi

if [ "$FIRMWARE" = "uefi" ] && [ "$OVMF_AVAILABLE" -eq 0 ]; then
  die "Démarrage UEFI demandé mais OVMF est introuvable. Installez le paquet ovmf (sudo apt install ovmf)."
fi

UEFI_TMP=""
cleanup() {
  if [ -n "${UEFI_TMP:-}" ] && [ -d "$UEFI_TMP" ]; then
    rm -rf "$UEFI_TMP"
  fi
}
trap cleanup EXIT

# -----------------------------------------------------------------------------
# Disque qcow2
# -----------------------------------------------------------------------------
STUDIA_VERSION_VALUE="${STUDIA_VERSION:-}"
if [ -z "$STUDIA_VERSION_VALUE" ]; then
  STUDIA_VERSION_VALUE="$(tr -d '[:space:]' <"$ROOT/VERSION" 2>/dev/null || echo live)"
fi
[ -n "$STUDIA_VERSION_VALUE" ] || STUDIA_VERSION_VALUE="live"

QEMU_ARGS=(
  -name "Studia $STUDIA_VERSION_VALUE"
  -machine "$MACHINE"
  -cpu "$CPU_MODEL"
  -smp "$CPUS"
  -m "$RAM"
  -cdrom "$ISO"
  -boot "order=d,menu=on"
  -device qemu-xhci
  -device usb-tablet
  -nic "user,model=virtio-net-pci"
)

if [ "$GL" -eq 1 ]; then
  QEMU_ARGS+=(-device virtio-vga-gl)
  QEMU_ARGS+=(-display "${DISPLAY_MODE},gl=on")
else
  QEMU_ARGS+=(-vga std)
  if [ "$DISPLAY_MODE" = "none" ]; then
    QEMU_ARGS+=(-display none -serial mon:stdio)
  else
    QEMU_ARGS+=(-display "$DISPLAY_MODE")
  fi
fi

if [ "$AUDIO" -eq 1 ]; then
  if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -S "$XDG_RUNTIME_DIR/pulse/native" ]; then
    QEMU_ARGS+=(
      -audiodev "pa,id=studia-audio,server=$XDG_RUNTIME_DIR/pulse/native"
      -device ich9-intel-hda
      -device "hda-duplex,audiodev=studia-audio"
    )
  elif [ -S /run/user/"$(id -u)"/pulse/native ]; then
    QEMU_ARGS+=(
      -audiodev "pa,id=studia-audio"
      -device ich9-intel-hda
      -device "hda-duplex,audiodev=studia-audio"
    )
  else
    warn "Aucun serveur PulseAudio/PipeWire détecté : audio ignoré."
  fi
fi

if [ -n "$DISK" ]; then
  if [ ! -e "$DISK" ]; then
    need_cmd qemu-img || die "qemu-img est absent. Installez qemu-utils (voir README.md)."
    mkdir -p "$(dirname -- "$DISK")"
    log "Création du disque $DISK ($DISK_SIZE)…"
    qemu-img create -f qcow2 "$DISK" "$DISK_SIZE" >/dev/null
  fi
  [ -f "$DISK" ] || die "Le disque $DISK n'est pas un fichier qcow2 valide."
  if [ "$SNAPSHOT" -eq 1 ]; then
    DISK_OPTS="file=$DISK,if=virtio,format=qcow2,snapshot=on"
  else
    DISK_OPTS="file=$DISK,if=virtio,format=qcow2,discard=unmap"
  fi
  QEMU_ARGS+=(-drive "$DISK_OPTS")
elif [ "$SNAPSHOT" -eq 1 ]; then
  warn "--snapshot sans --disk : l'ISO est déjà en lecture seule, aucune écriture à jeter."
fi

# -----------------------------------------------------------------------------
# Variables UEFI (NVRAM)
# -----------------------------------------------------------------------------
if [ "$FIRMWARE" = "uefi" ]; then
  if [ -n "$OVMF_VARS" ]; then
    if [ "$PERSIST_NVRAM" -eq 1 ]; then
      NVRAM="$STUDIA_OUTPUT_DIR/OVMF_VARS.fd"
      mkdir -p "$STUDIA_OUTPUT_DIR"
      [ -f "$NVRAM" ] || cp "$OVMF_VARS" "$NVRAM"
    else
      UEFI_TMP="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/studia-uefi.XXXXXX")"
      NVRAM="$UEFI_TMP/OVMF_VARS.fd"
      cp "$OVMF_VARS" "$NVRAM"
    fi
    QEMU_ARGS+=(
      -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
      -drive "if=pflash,format=raw,file=$NVRAM"
    )
  else
    # Ancien OVMF monolithique : -bios suffit.
    QEMU_ARGS+=(-bios "$OVMF_CODE")
  fi
fi

# -----------------------------------------------------------------------------
# Résumé et lancement
# -----------------------------------------------------------------------------
iso_size="$(du -h "$ISO" 2>/dev/null | cut -f1)"
printf '\n'
printf '  %sISO%s        : %s (%s)\n' "$C_BLUE" "$C_RESET" "$ISO" "${iso_size:-?}"
printf '  %sMachine%s    : %s, %s vCPU, %s Mio\n' "$C_BLUE" "$C_RESET" "$ACCEL_LABEL" "$CPUS" "$RAM"
printf '  %sFirmware%s   : %s\n' "$C_BLUE" "$C_RESET" "$FIRMWARE"
printf '  %sAffichage%s  : %s%s\n' "$C_BLUE" "$C_RESET" "$DISPLAY_MODE" "$( [ "$GL" -eq 1 ] && echo ' (OpenGL)' || true )"
if [ -n "$DISK" ]; then
  printf '  %sDisque%s     : %s%s\n' "$C_BLUE" "$C_RESET" "$DISK" "$( [ "$SNAPSHOT" -eq 1 ] && echo ' (éphémère)' || echo ' (persistant)' )"
fi
printf '\n'
printf 'Démarrage de QEMU… (Ctrl+C pour arrêter, Ctrl+Alt+G pour libérer la souris)\n\n'

set +e
qemu-system-x86_64 "${QEMU_ARGS[@]}" ${EXTRA[@]+"${EXTRA[@]}"}
status=$?
set -e

if [ "$status" -ne 0 ]; then
  warn "QEMU s'est arrêté avec le code $status."
  printf 'Consultez docs/depannage.md (section « Démarrage QEMU »).\n' >&2
fi

exit "$status"
