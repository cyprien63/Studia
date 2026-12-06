# Studia

**Studia** est une distribution Linux **live** basée sur **Debian** et le bureau
**GNOME**, pensée pour un usage étudiant : un système propre, rapide à démarrer,
en français, facile à personnaliser et à recompiler.

Le dépôt contient tout ce qu'il faut pour produire une ISO hybride amorçable en
BIOS (Legacy) et en UEFI, de façon reproductible, avec `live-build`.

| Élément | Valeur |
| --- | --- |
| Nom | Studia |
| Version | voir [`VERSION`](VERSION) (actuellement `0.5.0`) |
| Base | Debian `trixie` |
| Architecture | `amd64` |
| Bureau | GNOME 48, thème sombre Studia avec dock et icônes de bureau |
| Session live | utilisateur `studia`, connexion automatique, `sudo` sans mot de passe |
| Langue / clavier | `fr_FR.UTF-8` / français (`fr`) |
| Fuseau horaire | `Europe/Paris` |
| Image | ISO hybride BIOS + UEFI, compression squashfs `zstd` |

> Studia est un projet de distribution live. Elle ne dispose pas encore
> d'installateur graphique : elle est conçue pour être testée et utilisée
> depuis une clé USB ou une machine virtuelle.

---

## Sommaire

- [Aperçu](#aperçu)
- [Structure du dépôt](#structure-du-dépôt)
- [Dépendances](#dépendances)
- [Démarrage rapide](#démarrage-rapide)
- [Compiler depuis Windows avec Docker](#compiler-depuis-windows-avec-docker)
- [Le script `compile.sh`](#le-script-compilesh)
- [Le script `run.sh`](#le-script-runsh)
- [Construire et tester à la main](#construire-et-tester-à-la-main)
- [Comment le build est organisé](#comment-le-build-est-organisé)
- [Personnalisation rapide](#personnalisation-rapide)
- [Reproductibilité](#reproductibilité)
- [Dépannage](#dépannage)
- [Documentation détaillée](#documentation-détaillée)
- [Licence](#licence)

---

## Aperçu

Studia fournit :

- un bureau GNOME 48 volontairement ultra-minimal : GNOME Shell, GDM, la
  session, les réglages et les services essentiels ;
- GNOME Terminal comme seul favori, avec Nautilus installé uniquement comme
  dépendance de Desktop Icons NG pour gérer les icônes du bureau ;
- un dock flottant centré en bas, qui se masque quand une fenêtre le recouvre
  ou passe en plein écran et réapparaît au survol du bord inférieur ;
- des icônes de bureau sélectionnables et déplaçables à la souris ;
- la prise en charge du français (langue, clavier, polices) ;
- PipeWire, Bluetooth, gestion de l'énergie et portails XDG ;
- les firmwares Wi-Fi/GPU les plus courants (dépôt `non-free-firmware`) ;
- des valeurs par défaut GNOME appliquées via `dconf` système ;
- un outil `studia-info` utilisable dans le terminal ;
- un fond d'écran, un splash Plymouth et un écran GDM aux couleurs Studia ;
- des scripts de compilation et de test QEMU documentés.

---

## Structure du dépôt

```
Studia/
├── compil.bat                     # compilation via Docker depuis Windows
├── compile.sh                     # compilation complète de l'ISO
├── run.sh                         # lancement de l'ISO dans QEMU
├── VERSION                        # version de la distribution
├── README.md                      # documentation principale
├── AGENT.md                       # architecture et guide pour les agents
├── LICENSE
│
├── scripts/
│   ├── build.conf                 # configuration centrale du build
│   ├── lib/common.sh              # fonctions partagées (logs, ISO récente…)
│   └── docker/
│       ├── Dockerfile             # image Debian trixie de build
│       └── entrypoint.sh          # copie des sources et des artefacts
│
├── templates/                     # fichiers rendus par compile.sh
│   ├── os-release.in
│   ├── lsb-release.in
│   ├── issue.in
│   └── studia-version.in
│
├── config/                        # arborescence live-build
│   ├── package-lists/             # listes de paquets modulaires
│   │   ├── base.list.chroot
│   │   ├── desktop.list.chroot
│   │   ├── apps.list.chroot
│   │   ├── fonts.list.chroot
│   │   └── themes.list.chroot
│   │
│   ├── includes.chroot/           # fichiers copiés dans le système live
│   │   ├── etc/
│   │   │   ├── apt/apt.conf.d/99studia
│   │   │   ├── dconf/              # valeurs par défaut GNOME
│   │   │   ├── default/{locale,keyboard}
│   │   │   ├── gdm3/
│   │   │   │   ├── daemon.conf     # connexion automatique
│   │   │   │   └── greeter.dconf-defaults  # apparence de l'écran de connexion
│   │   │   ├── skel/               # squelette du profil live
│   │   │   ├── sudoers.d/studia
│   │   │   ├── hostname, hosts, issue.net
│   │   │   └── os-release, lsb-release, issue, studia-version (générés)
│   │   └── usr/
│   │       ├── lib/systemd/user/gnome-session@gnome.target.d/gnome.session.conf
│   │       ├── local/bin/studia-info
│   │       └── share/
│   │           ├── backgrounds/studia/studia-wallpaper.svg
│   │           ├── doc/studia/README.md
│   │           ├── gnome-session/sessions/gnome.session
│   │           ├── icons/hicolor/scalable/apps/studia-logo.svg
│   │           ├── pixmaps/studia-logo.svg
│   │           ├── plymouth/themes/studia/
│   │           ├── wayland-sessions/gnome.desktop
│   │           └── xsessions/gnome-xorg.desktop
│   │
│   ├── includes.binary/           # fichiers copiés à la racine de l'ISO
│   │   └── README.txt
│   │
│   ├── hooks/live/                # hooks exécutés dans le chroot
│   │   ├── 0100-studia-basics.hook.chroot
│   │   ├── 0200-studia-dconf.hook.chroot
│   │   └── 0300-studia-cleanup.hook.chroot
│   │
│   ├── bootloaders/splash.svg     # écran d'amorçage
│   └── archives/
│       ├── 00-studia-minimal.pref.chroot  # exclut le métapaquet gnome-session
│       └── README.md              # dépôts APT supplémentaires
│
└── docs/
    ├── logiciels.md               # ajouter/retirer des logiciels
    ├── fonctionnalites.md         # ajouter des fonctionnalités et services
    ├── interface.md               # personnaliser GNOME
    └── depannage.md               # résoudre les problèmes
```

Les dossiers `binary/`, `chroot/`, `cache/`, `dist/`, `logs/` et les fichiers
de configuration générés par `lb config` ne sont pas versionnés : ils sont
recréés par `compile.sh`.

---

## Dépendances

Le build doit être lancé sur une machine Debian ou Ubuntu récente, en `amd64`.

> Depuis Windows, utilisez [`compil.bat`](#compiler-depuis-windows-avec-docker) :
> Docker fournit l'environnement Debian et les dépendances sans installation
> locale.

### Paquets Debian / Ubuntu

```sh
sudo apt update
sudo apt install \
  live-build debootstrap xorriso squashfs-tools \
  mtools dosfstools e2fsprogs parted gdisk rsync cpio file \
  syslinux syslinux-common isolinux grub-pc-bin grub-efi-amd64-bin \
  wget curl git make zip unzip xz-utils zstd \
  qemu-system-x86 qemu-utils ovmf
```

- `live-build` ≥ 2024 est recommandé (options utilisées par `compile.sh`).
- `ovmf` n'est utile que pour tester en UEFI avec `run.sh`.
- `qemu-utils` fournit `qemu-img` pour les disques virtuels.
- `shellcheck` et `tree` sont facultatifs (qualité et affichage).

### Vérifier l'environnement

```sh
lb --version
qemu-system-x86_64 --version
command -v qemu-img
ls /dev/kvm            # présent si la virtualisation matérielle est active
```

Si `/dev/kvm` existe mais n'est pas accessible :

```sh
sudo usermod -aG kvm "$USER"
# puis se déconnecter et se reconnecter
```

> Le build nécessite les droits root. `compile.sh` élève automatiquement les
> privilèges avec `sudo -E` et rend les artefacts à l'utilisateur appelant.
> Ne lancez jamais `run.sh` avec `sudo`.

---

## Démarrage rapide

```sh
# 1. Compiler l'ISO (20 à 60 min selon la machine)
./compile.sh

# 2. Lancer la dernière ISO dans QEMU
./run.sh
```

À la fin du build :

```
dist/studia-0.5.0-amd64.iso
dist/studia-0.5.0-amd64.iso.sha256
dist/studia-0.5.0-amd64.contents
dist/studia-0.5.0-amd64.packages
dist/studia-0.5.0-amd64.files
dist/studia-0.5.0-amd64.size
dist/studia-latest.iso -> studia-0.5.0-amd64.iso
logs/build-YYYYMMDD-HHMMSS.log
```

Vérifier l'empreinte :

```sh
cd dist
sha256sum -c studia-0.5.0-amd64.iso.sha256
```

Écrire sur une clé USB (remplacer `/dev/sdX` par le bon périphérique) :

```sh
sudo dd if=dist/studia-0.5.0-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

---

## Compiler depuis Windows avec Docker

`compil.bat` lance le même build que `./compile.sh` depuis Windows, sans
installer `live-build` ni les outils Debian sur l'hôte.

### Prérequis

- Windows 10 ou 11 en 64 bits ;
- Docker Desktop démarré et configuré en mode **conteneurs Linux** ;
- environ 20 Gio libres pour l'image Docker, le cache et les artefacts ;
- Git pour Windows (facultatif, utilisé pour `SOURCE_DATE_EPOCH` et `git status`).

### Utilisation

```bat
compil.bat
compil.bat --clean
compil.bat --purge --verbose
compil.bat --print-config
```

Toutes les options de [`compile.sh`](#le-script-compilesh) sont acceptées et
transmises telles quelles. Les variables `STUDIA_*` définies dans le terminal
sont également transmises au conteneur, sauf `STUDIA_OUTPUT_DIR` et
`STUDIA_LOG_DIR` : les sorties restent dans `dist/` et `logs/` du dépôt.

### Fonctionnement

1. Vérification de `docker`, du daemon et du mode conteneurs Linux. Un message
   explicite s'affiche si Docker Desktop est absent ou arrêté.
2. Construction, ou réutilisation du cache, de l'image
   `studia-builder:trixie` à partir de `scripts/docker/Dockerfile`.
3. Montage du dépôt sur `/workspace` (`-w /workspace`) puis exécution de
   `./compile.sh` avec les arguments reçus.
4. Copie de `dist/` et `logs/` dans le dépôt Windows.

Le build s'exécute dans une copie placée sur le système de fichiers Linux du
conteneur. Cela évite les ralentissements des montages Windows, normalise les
fins de ligne CRLF en LF et contourne l'absence de liens symboliques fiables
sur certains partages. Le lien `dist/studia-latest.iso` peut donc manquer sous
Windows : utilisez l'ISO versionnée (`dist/studia-<version>-amd64.iso`).

SquashFS utilise automatiquement les processeurs disponibles dans Linux ou
dans la machine virtuelle Docker Desktop. Le niveau zstd par défaut est 10
pour accélérer la compression ; un niveau plus élevé réduit la taille de l'ISO
mais rallonge le build. Pour ajuster les deux paramètres :

```sh
STUDIA_BUILD_JOBS=8 STUDIA_SQUASHFS_LEVEL=10 ./compile.sh --clean
```

Sous PowerShell, les mêmes variables sont transmises à Docker :

```powershell
$env:STUDIA_BUILD_JOBS = "8"
$env:STUDIA_SQUASHFS_LEVEL = "10"
.\compil.bat --clean
```

`STUDIA_BUILD_JOBS` vide (valeur par défaut) détecte les processeurs visibles
par le build. Sous Windows, Docker Desktop ne peut utiliser que les CPU qui lui
sont alloués dans ses paramètres de ressources.

Un volume Docker nommé `studia-build-trixie` conserve l'état de `live-build`
entre les lancements, sans écrire les fichiers temporaires dans le dépôt.
Les artefacts supprimés de `dist/` sont aussi purgés du volume avant l'exécution,
pour éviter qu'une ancienne ISO soit restaurée sur l'hôte.
`--clean`, `--purge` et `--incremental` conservent ainsi leur rôle habituel.
Après `compil.bat --configure-only`, lancez `compil.bat --incremental` pour
continuer la compilation.

La première exécution télécharge l'image Debian et installe les paquets de
build ; les suivantes réutilisent le cache Docker. Pour forcer une
reconstruction complète de l'image :

```bat
docker build --no-cache -f scripts\docker\Dockerfile -t studia-builder:trixie scripts\docker
```

---

## Le script `compile.sh`

`compile.sh` enchaîne :

1. la vérification des commandes et de l'espace disque ;
2. le calcul d'un horodatage reproductible (`SOURCE_DATE_EPOCH`) ;
3. le rendu de `os-release`, `lsb-release`, `issue` et `studia-version` ;
4. le nettoyage des étapes précédentes (`--clean`, `--purge` ou `--incremental`) ;
5. la suppression des fichiers générés par un précédent `lb config` ;
6. un `lb config` déterministe (voir `scripts/build.conf`) ;
7. `lb build` ;
8. le rangement de l'ISO et de ses métadonnées dans `dist/`, avec SHA-256.

Le nettoyage doit précéder `lb config` : `lb clean` invalide l'étape de
configuration enregistrée par live-build.

### Options

| Option | Effet |
| --- | --- |
| `-h`, `--help` | Affiche l'aide. |
| `-V`, `--version` | Affiche la version de Studia. |
| `--suite CODE` | Distribution Debian (défaut : `trixie`). |
| `--arch ARCH` | Architecture (défaut : `amd64`). |
| `--mirror URL` | Miroir Debian principal. |
| `--security-mirror URL` | Miroir Debian `security`. |
| `--output DIR` | Dossier de sortie (défaut : `dist/`). |
| `--clean` | Nettoie chroot/binary/stages, conserve le cache APT. |
| `--purge` | Nettoie tout, y compris le cache APT. |
| `--incremental` | Ne nettoie pas (build incrémental, déconseillé). |
| `--configure-only` | Configure et nettoie, puis s'arrête avant `lb build`. |
| `--print-config` | Affiche la commande `lb config` complète et quitte. |
| `-v`, `--verbose` | Sortie live-build plus détaillée. |

Toutes les valeurs de `scripts/build.conf` peuvent être surchargées par une
variable d'environnement :

```sh
STUDIA_BUILD_JOBS=8 STUDIA_SQUASHFS_LEVEL=10 ./compile.sh --clean
STUDIA_SUITE=bookworm ./compile.sh --purge
STUDIA_OUTPUT_DIR=/var/tmp/studia ./compile.sh
```

### Modes de nettoyage

| Mode | Cache APT | Chroot / binary | Usage |
| --- | --- | --- | --- |
| `--clean` (défaut) | conservé | supprimé | reconstruction normale |
| `--purge` | supprimé | supprimé | libérer de l'espace, repartir de zéro |
| `--incremental` | conservé | conservé | itérations rapides, à éviter après un changement de paquets |

Après une modification des listes de paquets, des hooks ou des includes,
utilisez toujours `./compile.sh --clean` (ou `--purge` en cas de doute).

---

## Le script `run.sh`

`run.sh` démarre la dernière ISO de `dist/` (ou une ISO passée en argument) avec :

- KVM si `/dev/kvm` est accessible, sinon émulation TCG ;
- 4 Gio de RAM par défaut (2 Gio si la machine a moins de 8 Gio) ;
- jusqu'à 4 vCPU ;
- UEFI (OVMF) si disponible, sinon BIOS ; les deux peuvent être forcés ;
- un disque qcow2 optionnel ;
- un affichage GTK, SDL, Spice ou sans interface.

### Options

| Option | Effet |
| --- | --- |
| `--iso CHEMIN` | ISO à démarrer, ou dossier contenant des ISO. |
| `--ram MIO` | Mémoire vive en Mio. |
| `--cpus N` | Nombre de vCPU. |
| `--disk [CHEMIN]` | Ajoute un disque qcow2 (défaut : `dist/studia.qcow2`). |
| `--disk-size TAILLE` | Taille du disque créé (défaut : `20G`). |
| `--uefi` / `--bios` | Force le firmware. |
| `--gl` | Active virtio-gpu + OpenGL. |
| `--display MODE` | `gtk` (défaut), `sdl`, `spice`, `none`. |
| `--headless` | Équivalent à `--display none` + console série. |
| `--audio` | Active la sortie audio PulseAudio/PipeWire. |
| `--snapshot` | Jette les écritures du disque après extinction. |
| `--persist` | Conserve les variables UEFI entre deux lancements. |
| `--no-kvm` | Force l'émulation TCG. |
| `--` | Passe les arguments suivants à QEMU. |

### Exemples

```sh
./run.sh                                  # dernière ISO, réglages automatiques
./run.sh --uefi --disk                    # UEFI + disque persistant de 20 Gio
./run.sh --ram 6144 --cpus 4 --gl         # machine plus confortable
./run.sh --snapshot --disk test.qcow2     # test jetable avec disque
./run.sh --headless -- -serial file:serial.log
./run.sh dist/studia-0.5.0-amd64.iso      # ISO explicite
```

Pour quitter QEMU : `Ctrl+C` dans le terminal, ou fermer la fenêtre.
`Ctrl+Alt+G` libère la souris.

---

## Construire et tester à la main

### Voir la commande `lb config` exacte

```sh
./compile.sh --print-config
```

### Configurer puis compiler manuellement

```sh
./compile.sh --configure-only
sudo lb build
```

L'ISO produite s'appelle `studia-amd64.hybrid.iso` à la racine du dépôt.

### Configuration manuelle complète

```sh
cd /chemin/vers/Studia

sudo lb config \
  --mode debian \
  --distribution trixie \
  --architecture amd64 \
  --binary-images iso-hybrid \
  --bootloaders "syslinux grub-efi" \
  --uefi-secure-boot auto \
  --image-name studia \
  --iso-volume STUDIA \
  --archive-areas "main contrib non-free non-free-firmware" \
  --bootappend-live "boot=live components quiet splash username=studia user-fullname=Studia hostname=studia locales=fr_FR.UTF-8 keyboard-layouts=fr timezone=Europe/Paris" \
  --chroot-squashfs-compression-type zstd \
  --chroot-squashfs-compression-level 10 \
  --debian-installer none \
  --source false \
  --zsync false

sudo lb build
```

`compile.sh --print-config` ajoute les miroirs, la sécurité, les métadonnées ISO
et les options de reproductibilité : préférez-le pour éviter les oublis.

### Tester l'ISO à la main

BIOS, avec KVM :

```sh
qemu-system-x86_64 \
  -enable-kvm -machine q35,accel=kvm -cpu host \
  -m 4096 -smp 4 \
  -cdrom dist/studia-0.5.0-amd64.iso \
  -boot d
```

UEFI (OVMF) :

```sh
cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/studia-vars.fd
qemu-system-x86_64 \
  -enable-kvm -machine q35,accel=kvm -cpu host \
  -m 4096 -smp 4 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/studia-vars.fd \
  -cdrom dist/studia-0.5.0-amd64.iso \
  -boot d
```

### Nettoyer

```sh
sudo lb clean --all      # garde le cache APT
sudo lb clean --purge    # supprime aussi le cache APT
```

`compile.sh` s'en charge automatiquement ; ces commandes servent au dépannage.

---

## Comment le build est organisé

### `config/package-lists/`

Chaque fichier `*.list.chroot` est une liste de paquets. Les commentaires `#`
sont autorisés, ainsi que les directives conditionnelles de live-build
(`#if`, `#nif`) et les lignes `!commande`. Les listes sont volontairement
séparées par thème :

- `base` : noyau, réseau, stockage, firmware, outils système ;
- `desktop` : GNOME ultra-minimal, GDM, session, PipeWire, Bluetooth,
  gestion de l'énergie et portails XDG ;
- `apps` : GNOME Terminal uniquement ;
- `fonts` : Inter, JetBrains Mono, Cantarell, DejaVu, Noto Emoji ;
- `themes` : Adwaita, Papirus.

`live-build` ajoute automatiquement `live-boot`, `live-config`,
`live-config-systemd` et `systemd-sysv` dans `live.list.chroot` (généré).

Les recommandations APT sont désactivées (`STUDIA_APT_RECOMMENDS=false`) :
chaque composant indispensable est donc listé explicitement. Le fichier
`config/archives/00-studia-minimal.pref.chroot` exclut le métapaquet
`gnome-session` et ses composants GNOME supplémentaires. Desktop Icons NG
installe Nautilus comme dépendance nécessaire aux icônes et aux opérations sur
le bureau. Studia fournit ses propres définitions de session et utilise
`gnome-session-bin`.

### `config/includes.chroot/`

Copié tel quel dans le système live après l'installation des paquets. C'est ici
que se trouvent les fichiers `/etc`, les binaires locaux, les thèmes et les
fonds d'écran. On y trouve aussi les définitions de session GNOME
(`usr/share/gnome-session/sessions/gnome.session`,
`usr/share/wayland-sessions/gnome.desktop`,
`usr/share/xsessions/gnome-xorg.desktop`) et le drop-in systemd associé, qui
remplacent ceux du métapaquet `gnome-session`.

### `config/includes.binary/`

Copié à la racine de l'ISO (le fichier `README.txt` visible sur la clé).

### `config/hooks/live/*.hook.chroot`

Hooks exécutés dans le chroot, après les paquets et avant le squashfs :

1. `0100-studia-basics` : locales, fuseau horaire, hostname, sudoers, services,
   caches et thème Plymouth Studia avec reconstruction de l'initramfs ;
2. `0200-studia-dconf` : compilation de la base `dconf` système ;
3. `0300-studia-cleanup` : nettoyage APT, journaux, `machine-id`, clés SSH.

Un hook qui échoue fait échouer le build : c'est volontaire.

### `config/archives/`

Dépôts APT supplémentaires (clés, préférences, sources). Voir le README du
dossier et [`docs/logiciels.md`](docs/logiciels.md).

### `config/bootloaders/splash.svg`

Image affichée par les menus d'amorçage Syslinux/GRUB.

Le splash de la session de démarrage est distinct : il est défini dans
`config/includes.chroot/usr/share/plymouth/themes/studia/` et activé par le
hook `0100-studia-basics`.

### `templates/`

Fichiers `.in` rendus par `compile.sh` avec la version et la suite Debian. Les
fichiers générés sont ignorés par Git.

---

## Personnalisation rapide

### Ajouter un paquet

```sh
echo "votre-paquet" >> config/package-lists/apps.list.chroot
./compile.sh --clean
```

### Retirer un paquet

Éditez la liste concernée, puis :

```sh
./compile.sh --clean
```

### Changer le fond d'écran

Remplacez `config/includes.chroot/usr/share/backgrounds/studia/studia-wallpaper.svg`
et ajustez éventuellement les URI dans
`config/includes.chroot/etc/dconf/db/local.d/00-studia-defaults`.

### Changer les valeurs GNOME par défaut

Éditez `config/includes.chroot/etc/dconf/db/local.d/00-studia-defaults`. Le hook
`0200-studia-dconf` recompile la base à chaque build. Pour tester une valeur :

```sh
gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'
```

Dash-to-Dock et Desktop Icons NG (`gnome-shell-extension-desktop-icons-ng`)
sont activés par défaut. Le dock est flottant et centré en bas ; il se masque
quand une fenêtre le recouvre ou passe en plein écran, puis réapparaît au
survol du bord inférieur. DING permet de déposer des fichiers et raccourcis sur
le bureau, puis de sélectionner plusieurs icônes en faisant glisser la souris
sur une zone vide.

### Changer la version

```sh
echo "0.6.0" > VERSION
./compile.sh --clean
```

### Changer la suite Debian

```sh
STUDIA_SUITE=bookworm ./compile.sh --purge
```

Vérifiez que les paquets existent dans la suite choisie : les noms évoluent
entre Debian.

---

## Reproductibilité

`compile.sh` :

- fixe `TZ=UTC` et `LC_ALL=C` ;
- calcule `SOURCE_DATE_EPOCH` depuis `STUDIA_SOURCE_DATE_EPOCH`, sinon depuis
  l'environnement, sinon depuis le dernier commit Git, sinon depuis la date de
  `VERSION` ;
- fixe les métadonnées ISO (application, éditeur, préparateur, volume) ;
- produit des sommes SHA-256.

Pour une date explicite :

```sh
STUDIA_SOURCE_DATE_EPOCH=1767225600 ./compile.sh --purge
```

Deux builds sur la même machine, avec le même cache et le même horodatage,
donnent des ISO très proches ; les dépôts Debian pouvant évoluer, une
reproductibilité bit-à-bit stricte nécessite un miroir figé (snapshot Debian).

---

## Dépannage

Les causes les plus fréquentes :

| Symptôme | Piste |
| --- | --- |
| `Root privileges needed` | Lancez `./compile.sh`, il élève les droits. |
| Docker Desktop arrêté | Démarrez-le en mode conteneurs Linux ; `compil.bat` affiche la cause. |
| Paquet introuvable | Vérifiez la suite, le miroir et `non-free-firmware`. |
| Build bloqué au téléchargement | Réseau/proxy, miroir, cache APT. |
| Plus d'espace disque | `./compile.sh --purge`, libérez ≥ 20 Gio. |
| Écran noir dans QEMU | Testez `--bios`, `--gl`, ou augmentez `--ram`. |
| QEMU très lent | Activez KVM (`/dev/kvm`, groupe `kvm`). |
| Session GNOME absente | Vérifiez `gdm3`, `gnome-session-bin`, les fichiers de session fournis et les logs de build. |
| UEFI ne démarre pas | Installez `ovmf`, testez `--bios`, vérifiez la clé USB. |

Guide complet : [`docs/depannage.md`](docs/depannage.md).

---

## Documentation détaillée

- [`docs/logiciels.md`](docs/logiciels.md) — ajouter/retirer des logiciels,
  gérer les listes de paquets, les dépôts APT et les hooks APT.
- [`docs/fonctionnalites.md`](docs/fonctionnalites.md) — ajouter des scripts,
  des services systemd, des outils maison et modifier la configuration système.
- [`docs/interface.md`](docs/interface.md) — personnaliser GNOME : thèmes,
  icônes, fond d'écran, extensions, `dconf`/`gsettings`.
- [`docs/depannage.md`](docs/depannage.md) — build, dépendances, cache, QEMU,
  erreurs de configuration.
- [`AGENT.md`](AGENT.md) — architecture complète du dépôt, rôle de chaque
  fichier, pipeline de build, règles et checklist pour les agents.

---

## Licence

MIT — voir [`LICENSE`](LICENSE).

Les composants logiciels inclus dans l'ISO (Debian, GNOME, GNOME Terminal,
etc.) conservent leurs licences respectives.
