# AGENT.md — guide de prise en main pour agents

Ce fichier décrit l'architecture complète de **Studia**, le rôle de chaque
fichier, le pipeline de construction et les règles à respecter. Il s'adresse à
tout agent (humain ou IA) qui doit comprendre, modifier, tester ou documenter le
dépôt sans casser son fonctionnement.

> **Langue du projet** : la documentation utilisateur et les commentaires sont
> en français. Les noms de variables, fichiers, paquets et commandes restent en
> anglais ou en français selon les conventions existantes.

---

## 1. En bref

Studia est une distribution Linux **live**, basée sur **Debian trixie** et
**GNOME**, construite avec **live-build**. Elle est volontairement
**ultra-minimale** :

- **GNOME Terminal** est le seul favori du dock ;
- Dash-to-Dock affiche un dock flottant centré en bas, masqué par les fenêtres
  maximisées ou en plein écran et révélé au survol du bord inférieur ;
- Desktop Icons NG permet les raccourcis et la sélection multiple sur le
  bureau ; Nautilus est présent uniquement comme sa dépendance fonctionnelle ;
- GNOME Paramètres et les outils d'administration restent présents en tant que
  composants système ;
- aucun navigateur, aucune suite bureautique, aucun lecteur multimédia, aucune
  visionneuse ni magasin d'applications ;
- les *Recommends* APT sont désactivés ;
- le métapaquet `gnome-session` est exclu du build ; Nautilus vient de DING ;
- l'utilisateur live est `studia`, avec connexion automatique et `sudo` sans
  mot de passe ;
- l'image est une ISO hybride BIOS + UEFI, en français, fuseau Europe/Paris.

Le dépôt ne fournit **pas d'installateur graphique**. Studia est conçue pour
être testée et utilisée depuis une clé USB ou une machine virtuelle.

---

## 2. Règles d'or pour un agent

1. **Lire avant d'agir** : `README.md`, puis le document concerné dans `docs/`.
   Ne pas déduire le fonctionnement uniquement des noms de fichiers.
2. **Ne pas réintroduire `gnome-core`, `gnome`, ni `gnome-session`** sans
   modifier aussi les définitions de session et l'épingle APT. Ces métapaquets
   tirent Nautilus et de nombreuses applications.
3. **Toujours lister explicitement les dépendances utiles** : les Recommends et
   Suggests sont désactivés dans `scripts/build.conf` et dans l'image.
4. **Ne pas ajouter d'application utilisateur** sans demande explicite.
   `gnome-terminal` reste l'unique favori ; Nautilus est une dépendance
   approuvée de Desktop Icons NG pour les icônes du bureau.
5. **Reconstruire proprement** après toute modification de paquets, hooks ou
   includes : `./compile.sh --clean`, ou `--purge` en cas de doute. Un build
   incrémental peut conserver un état incohérent.
6. **Synchroniser la documentation** : toute modification fonctionnelle doit
   être répercutée dans `README.md` et/ou le fichier `docs/` concerné.
7. **Ne jamais lancer QEMU en root** : `run.sh` refuse déjà de le faire.
   `compile.sh` élève automatiquement les privilèges avec `sudo -E`.
8. **Ne pas committer les artefacts** : `dist/`, `binary/`, `chroot/`,
   `cache/`, `logs/`, `auto/`, les ISO et les fichiers générés sont ignorés.
9. **Préserver le travail utilisateur** : ne pas supprimer ou écraser des
   fichiers non liés à la tâche. Vérifier `git status` avant toute suppression.
10. **Valider avant de conclure** : syntaxe des scripts, compilation dconf,
    `lb config` et, si possible, build complet. Voir la section 14.
11. **Pas de secrets** : aucune clé privée, mot de passe ou jeton dans le
    dépôt. Les clés publiques APT vont dans `config/archives/`.
12. **Rester cohérent avec le style** : UTF-8, fins de ligne LF, espaces de 2
    (voir `.editorconfig`), scripts `set -e`/`set -Eeuo pipefail`.
13. **Build Windows via Docker** : utiliser `compil.bat`. Le script d'entrée
    `scripts/docker/entrypoint.sh` copie les sources dans `/build`, normalise
    CRLF→LF et recopie `dist/` et `logs/` ; ne pas supposer que le montage
    Windows supporte les liens symboliques ou des permissions Unix fiables.

---

## 3. Carte complète du dépôt

```text
Studia/
├── AGENT.md                         # ce guide
├── README.md                        # documentation principale
├── VERSION                          # version courante (0.5.0)
├── LICENSE                          # licence MIT
├── .editorconfig                    # style d'édition
├── .gitignore                       # artefacts et fichiers temporaires
├── compil.bat                       # build via Docker depuis Windows
├── compile.sh                       # build complet de l'ISO
├── run.sh                           # lancement QEMU
│
├── scripts/
│   ├── build.conf                   # configuration centrale du build
│   ├── docker/
│   │   ├── Dockerfile               # image Debian trixie de build
│   │   └── entrypoint.sh            # copie sources/artefacts et CRLF→LF
│   └── lib/
│       └── common.sh                # logs, couleurs, helpers partagés
│
├── templates/
│   ├── issue.in                     # /etc/issue rendu au build
│   ├── lsb-release.in               # /etc/lsb-release rendu au build
│   ├── os-release.in                # /etc/os-release rendu au build
│   └── studia-version.in            # /etc/studia-version rendu au build
│
├── docs/
│   ├── depannage.md                 # diagnostic build / ISO / QEMU / session
│   ├── fonctionnalites.md           # services, scripts, hooks, persistance
│   ├── interface.md                 # personnalisation GNOME / dconf
│   └── logiciels.md                 # paquets, dépôts APT, Recommends
│
└── config/                          # arborescence lue par live-build
    ├── archives/
    │   ├── 00-studia-minimal.pref.chroot   # pin gnome-session = -1
    │   └── README.md                       # dépôts APT supplémentaires
    │
    ├── bootloaders/
    │   └── splash.svg                # image des menus Syslinux/GRUB
    │
    ├── hooks/
    │   └── live/
    │       ├── 0100-studia-basics.hook.chroot    # services, caches, Plymouth, bureau
    │       ├── 0200-studia-dconf.hook.chroot     # compilation dconf
    │       └── 0300-studia-cleanup.hook.chroot   # nettoyage final
    │
    ├── includes.binary/
    │   └── README.txt                # fichier à la racine de l'ISO
    │
    ├── includes.chroot/
    │   ├── etc/
    │   │   ├── apt/apt.conf.d/99studia
    │   │   ├── dconf/db/local.d/00-studia-defaults
    │   │   ├── dconf/profile/user
    │   │   ├── default/keyboard
    │   │   ├── default/locale
    │   │   ├── gdm3/daemon.conf
    │   │   ├── gdm3/greeter.dconf-defaults
    │   │   ├── hostname
    │   │   ├── hosts
    │   │   ├── issue.net
    │   │   ├── skel/.config/gnome-initial-setup-done
    │   │   └── sudoers.d/studia
    │   └── usr/
    │       ├── lib/systemd/user/
    │       │   └── gnome-session@gnome.target.d/gnome.session.conf
    │       ├── local/bin/studia-info
    │       └── share/
    │           ├── backgrounds/studia/studia-wallpaper.svg
    │           ├── doc/studia/README.md
    │           ├── gnome-session/sessions/gnome.session
    │           ├── icons/hicolor/scalable/apps/studia-logo.svg
    │           ├── pixmaps/studia-logo.svg
    │           ├── plymouth/themes/studia/
    │           ├── wayland-sessions/gnome.desktop
    │           └── xsessions/gnome-xorg.desktop
    │
    └── package-lists/
        ├── apps.list.chroot          # gnome-terminal uniquement
        ├── base.list.chroot          # socle, réseau, stockage, firmware
        ├── desktop.list.chroot       # GNOME/GDM/session/services
        ├── fonts.list.chroot         # polices
        └── themes.list.chroot        # icônes et thème
```

### Dossiers générés, non versionnés

Ces dossiers et fichiers sont créés par `compile.sh`, `lb config` ou `lb build`
et couverts par `.gitignore` :

- `auto/`, `config/` généré (`config/apt`, `config/binary`, `config/chroot`,
  `config/common`, `config/source`, etc.) ;
- `config/package-lists/live.list.chroot` ;
- `config/hooks/normal/` et les liens vers les hooks par défaut ;
- les fichiers d'identité rendus :
  `config/includes.chroot/etc/{os-release,lsb-release,issue,studia-version}` ;
- `cache/`, `chroot/`, `binary/`, `dist/`, `logs/`, `local/`, `.build/` ;
- `*.iso`, `*.img`, `*.qcow2`, `*.squashfs`, `*.packages`, `*.contents`,
  `*.files`, `*.size`, `*.sha256`, `*.log`, etc.

---

## 4. Rôle détaillé des fichiers

### Racine

| Fichier | Rôle |
| --- | --- |
| `README.md` | Documentation principale : aperçu, structure, dépendances, build, QEMU, personnalisation, dépannage. |
| `VERSION` | Version de Studia, lue par `compile.sh` et `run.sh`. |
| `compil.bat` | Lanceur Windows : vérifie Docker, construit l'image de build, monte le dépôt et exécute `./compile.sh` avec `%*`. |
| `compile.sh` | Orchestrateur du build : vérifications, rendu des templates, `lb config`, nettoyage, `lb build`, rangement dans `dist/`. |
| `run.sh` | Lance la dernière ISO dans QEMU avec KVM/UEFI/BIOS/disque/affichage. |
| `.gitignore` | Exclut les artefacts de build et fichiers temporaires. |
| `.editorconfig` | UTF-8, LF, newline final, espaces de 2, Markdown sans trim. |
| `LICENSE` | Licence MIT du dépôt. |
| `AGENT.md` | Ce guide d'architecture et de règles. |

### `scripts/`

| Fichier | Rôle |
| --- | --- |
| `build.conf` | Valeurs par défaut de tout le build, surchargeables par environnement ou options CLI. |
| `lib/common.sh` | `log`, `warn`, `die`, `success`, `is_true`, `need_cmd`, `find_latest_iso`, couleurs. |
| `docker/Dockerfile` | Image `debian:trixie-slim` avec `live-build`, `debootstrap`, `xorriso`, `squashfs-tools`, chargeurs et outils ISO. |
| `docker/entrypoint.sh` | Point d'entrée du conteneur : copie le dépôt dans `/build`, normalise CRLF→LF, exécute `compile.sh`, recopie `dist/` et `logs/`. |

### `templates/`

Les fichiers `.in` sont rendus par `compile.sh` avec `sed` :

| Template | Destination |
| --- | --- |
| `os-release.in` | `config/includes.chroot/etc/os-release` |
| `lsb-release.in` | `config/includes.chroot/etc/lsb-release` |
| `issue.in` | `config/includes.chroot/etc/issue` |
| `studia-version.in` | `config/includes.chroot/etc/studia-version` |

Variables remplacées : `@STUDIA_NAME@`, `@STUDIA_VERSION@`,
`@STUDIA_SUITE@`. Les destinations sont ignorées par Git.

### `config/package-lists/`

Chaque ligne non vide est un paquet Debian. Les commentaires commencent par
`#`. live-build ajoute automatiquement `live-boot`, `live-config`,
`live-config-systemd` et `systemd-sysv` via `live.list.chroot` généré.

| Liste | Contenu |
| --- | --- |
| `base.list.chroot` | Noyau, locales, console, Plymouth, sudo, outils système, réseau, stockage, diagnostic, firmwares. |
| `desktop.list.chroot` | GNOME Shell, Dash-to-Dock, Desktop Icons NG, GDM, session GNOME, réglages, contrôle, clés, portails, PipeWire, Bluetooth, Xorg/Wayland, IBus ; DING apporte Nautilus. |
| `apps.list.chroot` | `gnome-terminal` uniquement. |
| `fonts.list.chroot` | `fontconfig`, Cantarell, DejaVu, Inter, JetBrains Mono, Noto Color Emoji. |
| `themes.list.chroot` | `adwaita-icon-theme`, `papirus-icon-theme`. |

### `config/hooks/live/`

Hooks exécutés **dans le chroot**, après l'installation des paquets, avant le
squashfs. Ils doivent être exécutables et idempotents autant que possible.

| Hook | Actions |
| --- | --- |
| `0100-studia-basics.hook.chroot` | Active les locales et services, configure Plymouth, reconstruit l'initramfs, les caches et `/etc/skel/Desktop`. |
| `0200-studia-dconf.hook.chroot` | Écrit `/etc/dconf/profile/user`, force les permissions, exécute `dconf update`, vérifie la base compilée. |
| `0300-studia-cleanup.hook.chroot` | Nettoie APT, `/tmp`, journaux, `machine-id`, clés SSH, baux DHCP, historiques shell. |

### `config/includes.chroot/`

Copié tel quel dans le système live après l'installation des paquets.

| Fichier | Rôle |
| --- | --- |
| `etc/apt/apt.conf.d/99studia` | Désactive Recommends/Suggests, `Acquire::Retries "3"`, pas de traduction APT. |
| `etc/dconf/profile/user` | `user-db:user` + `system-db:local`. |
| `etc/dconf/db/local.d/00-studia-defaults` | Thème sombre, fond, clavier fr, favori Terminal, barre Dash-to-Dock et DING. |
| `etc/default/keyboard` | Clavier `fr`, modèle `pc105`. |
| `etc/default/locale` | `LANG=fr_FR.UTF-8`, `LANGUAGE=fr_FR:fr`. |
| `etc/gdm3/daemon.conf` | Connexion automatique de `studia`, `InitialSetupEnable=false`. |
| `etc/gdm3/greeter.dconf-defaults` | Logo, bannière et fond d'écran de l'écran de connexion GDM. |
| `etc/hostname` | `studia`. |
| `etc/hosts` | `localhost` et `studia`. |
| `etc/issue.net` | Bannière texte Studia. |
| `etc/skel/.config/gnome-initial-setup-done` | Marqueur pour ne pas relancer la configuration initiale GNOME. |
| `etc/sudoers.d/studia` | `studia ALL=(ALL:ALL) NOPASSWD: ALL`, permissions 0440 forcées par le hook. |
| `usr/local/bin/studia-info` | Résumé système en CLI, sans entrée `.desktop`. |
| `usr/share/doc/studia/README.md` | Aide embarquée dans l'ISO. |
| `usr/share/gnome-session/sessions/gnome.session` | Définition de session GNOME Studia, remplace celle du métapaquet Debian. |
| `usr/lib/systemd/user/gnome-session@gnome.target.d/gnome.session.conf` | Drop-in systemd utilisateur : cible les composants GNOME et `org.gnome.Shell.target`. |
| `usr/share/wayland-sessions/gnome.desktop` | Entrée de session Wayland pour GDM. |
| `usr/share/xsessions/gnome-xorg.desktop` | Entrée de session Xorg de secours. |
| `usr/share/backgrounds/studia/studia-wallpaper.svg` | Fond d'écran Studia. |
| `usr/share/icons/hicolor/scalable/apps/studia-logo.svg` | Logo principal. |
| `usr/share/pixmaps/studia-logo.svg` | Copie du logo. |
| `usr/share/plymouth/themes/studia/` | Écrans animés de démarrage et d'arrêt avec indicateur de progression. |

### `config/includes.binary/`

| Fichier | Rôle |
| --- | --- |
| `README.txt` | Notice visible à la racine de la clé/ISO : écriture USB, démarrage, session live, vérification SHA-256. |

### `config/archives/`

| Fichier | Rôle |
| --- | --- |
| `00-studia-minimal.pref.chroot` | Épingle `gnome-session` à `-1`, uniquement pendant le build. |
| `README.md` | Convention des suffixes live-build pour sources, préférences, clés et configuration APT. |

### `config/bootloaders/`

| Fichier | Rôle |
| --- | --- |
| `splash.svg` | Image affichée par les menus d'amorçage Syslinux et GRUB. |

### `docs/`

| Fichier | Contenu |
| --- | --- |
| `logiciels.md` | Où sont déclarés les paquets, ajout/retrait, Recommends désactivés, métapaquets GNOME, dépôts APT, hooks APT, cas concrets. |
| `interface.md` | dconf/gsettings, thèmes, icônes, polices, fond d'écran, GDM, favoris, extensions, réglages divers, checklist. |
| `fonctionnalites.md` | Outils CLI, entrées de menu, services systemd, démarrage graphique, premier démarrage, paramètres noyau, modules, udev, paquets maison, hooks, persistance. |
| `depannage.md` | Échecs de build, paquets, hooks, cache, configuration, démarrage ISO, QEMU, session live, diagnostic d'ISO, réinitialisation. |

---

## 5. Pipeline de construction

`compile.sh` suit cet ordre :

1. **Analyse des options** et chargement de `scripts/build.conf`.
2. **Validation** de la version, de la suite, de l'architecture et du mode de
   nettoyage.
3. **Construction de la commande `lb config`** (`--print-config` peut
   l'afficher).
4. **Élévation de privilèges** avec `sudo -E` si nécessaire, puis `umask 022`.
5. **Journalisation** dans `logs/build-YYYYMMDD-HHMMSS.log` via `tee`.
6. **Vérification des dépendances** : `lb`, `debootstrap`, `xorriso`,
   `mksquashfs`, `cpio`, `wget`, `rsync`, `file`, `sed`, `awk`, `grep`, `tee`.
7. **Vérification de l'espace disque** (avertissement sous 15 Gio).
8. **Calcul de `SOURCE_DATE_EPOCH`** : variable explicite, environnement,
   dernier commit Git, puis date de `VERSION`.
9. **Rendu des templates** d'identité.
10. **Nettoyage** selon `--clean` (défaut), `--purge` ou `--incremental`.
    Il précède `lb config`, car `lb clean` invalide l'étape de configuration
    suivie par live-build.
11. **Suppression de la configuration générée** par un précédent `lb config`.
12. **`lb config`** avec les options déterministes.
13. **`lb build`** (ou arrêt après configuration avec `--configure-only`).
14. **Rangement** de l'ISO et des sidecars dans `dist/`, calcul SHA-256, lien
    `studia-latest.iso`, restitution des droits à l'utilisateur appelant.

### Options `lb config` utilisées

```text
--mode debian
--distribution trixie
--parent-distribution trixie
--architecture amd64
--binary-images iso-hybrid
--bootloaders "syslinux grub-efi"
--uefi-secure-boot auto
--image-name studia
--iso-application Studia
--iso-preparer "Studia build system"
--iso-publisher "Studia Project"
--iso-volume STUDIA
--bootappend-live "boot=live components quiet splash username=studia user-fullname=Studia hostname=studia locales=fr_FR.UTF-8 keyboard-layouts=fr timezone=Europe/Paris"
--bootappend-live-failsafe "boot=live components memtest noapic noapm nodma nomce nosmp nosplash vga=788 username=studia hostname=studia locales=fr_FR.UTF-8 keyboard-layouts=fr timezone=Europe/Paris"
--archive-areas "main contrib non-free non-free-firmware"
--parent-archive-areas "main contrib non-free non-free-firmware"
--mirror-bootstrap http://deb.debian.org/debian
--mirror-chroot http://deb.debian.org/debian
--mirror-binary http://deb.debian.org/debian
--mirror-chroot-security http://security.debian.org/debian-security
--mirror-binary-security http://security.debian.org/debian-security
--security true
--updates true
--backports false
--apt-recommends false
--apt-source-archives false
--apt-indices true
--chroot-filesystem squashfs
--chroot-squashfs-compression-type zstd
--chroot-squashfs-compression-level 10
--compression none
--checksums sha256
--linux-flavours amd64
--initramfs live-boot
--initsystem systemd
--system live
--debian-installer none
--firmware-chroot true
--firmware-binary true
--source false
--zsync false
```

Selon les variables, `compile.sh` peut ajouter `--ignore-system-defaults` et
`--verbose`.

### Sorties

```text
dist/studia-<version>-amd64.iso
dist/studia-<version>-amd64.iso.sha256
dist/studia-<version>-amd64.contents
dist/studia-<version>-amd64.files
dist/studia-<version>-amd64.packages
dist/studia-<version>-amd64.size
dist/studia-latest.iso -> studia-<version>-amd64.iso
logs/build-YYYYMMDD-HHMMSS.log
```

L'ISO temporaire produite à la racine est `studia-amd64.hybrid.iso` (ou
`studia-amd64.iso` selon la version de live-build), puis déplacée dans `dist/`.

### Variante Windows / Docker

`compil.bat` ne réimplémente pas le pipeline : il vérifie Docker Desktop
(daemon et mode conteneurs Linux), construit l'image `studia-builder:trixie`
déclarée dans `scripts/docker/Dockerfile`, monte le dépôt sur `/workspace`
avec `-w /workspace`, puis exécute `./compile.sh` avec `%*`.

`scripts/docker/entrypoint.sh` :

1. copie les sources dans `/build`, sur le système de fichiers du conteneur,
   en excluant `.git`, `dist/`, `logs/`, les caches et les artefacts ;
2. convertit les fichiers texte de CRLF en LF et restaure les bits exécutables
   des scripts et hooks ;
3. exécute `compile.sh` puis recopie `dist/` et `logs/` vers `/workspace`.

Cette copie évite la lenteur des montages Windows, les scripts Bash en CRLF et
l'absence fréquente de liens symboliques. Le lien `dist/studia-latest.iso` peut
donc manquer sur l'hôte Windows. `compil.bat` calcule aussi `SOURCE_DATE_EPOCH`
depuis Git sur l'hôte, car `.git` n'est pas copié dans le conteneur.

---

## 6. Configuration centrale `scripts/build.conf`

Toutes les valeurs sont surchargeables par variable d'environnement ou par
option CLI.

| Variable | Défaut | Rôle |
| --- | --- | --- |
| `STUDIA_NAME` | `Studia` | Nom affiché. |
| `STUDIA_VERSION` | vide | Vide = lire `VERSION`. |
| `STUDIA_IMAGE_NAME` | `studia` | Préfixe des fichiers ISO. |
| `STUDIA_SUITE` | `trixie` | Suite Debian. |
| `STUDIA_ARCH` | `amd64` | Architecture. |
| `STUDIA_MIRROR` | `http://deb.debian.org/debian` | Miroir principal. |
| `STUDIA_SECURITY_MIRROR` | `http://security.debian.org/debian-security` | Miroir sécurité. |
| `STUDIA_ARCHIVE_AREAS` | `main contrib non-free non-free-firmware` | Sections APT. |
| `STUDIA_BACKPORTS` | `false` | Active backports. |
| `STUDIA_BOOTLOADERS` | `syslinux grub-efi` | Chargeurs BIOS + UEFI. |
| `STUDIA_SECURE_BOOT` | `auto` | Secure Boot : `auto`, `enable`, `disable`. |
| `STUDIA_APT_RECOMMENDS` | `false` | Recommends APT. **Ne pas passer à `true` sans revoir tout le modèle minimal.** |
| `STUDIA_FIRMWARE_CHROOT` | `true` | Firmware dans le chroot. |
| `STUDIA_FIRMWARE_BINARY` | `true` | Firmware côté binaire. |
| `STUDIA_IGNORE_SYSTEM_DEFAULTS` | `true` | Ignore les valeurs système de live-build. |
| `STUDIA_SQUASHFS_COMPRESSION` | `zstd` | Compression squashfs. |
| `STUDIA_SQUASHFS_LEVEL` | `10` | Niveau zstd, plus bas pour accélérer le build. |
| `STUDIA_BUILD_JOBS` | processeurs visibles | Nombre de processeurs utilisés par `mksquashfs`. |
| `STUDIA_BOOTAPPEND_LIVE` | voir ci-dessus | Paramètres du démarrage live normal. |
| `STUDIA_BOOTAPPEND_FAILSAFE` | voir ci-dessus | Paramètres du démarrage de secours. |
| `STUDIA_ISO_VOLUME` | `STUDIA` | Label ISO. |
| `STUDIA_ISO_APPLICATION` | `Studia` | Métadonnée ISO. |
| `STUDIA_ISO_PREPARER` | `Studia build system` | Métadonnée ISO. |
| `STUDIA_ISO_PUBLISHER` | `Studia Project` | Métadonnée ISO. |
| `STUDIA_CLEAN_MODE` | `all` | `all`, `purge` ou `none`. |
| `STUDIA_OUTPUT_DIR` | `$ROOT/dist` | Sortie ISO. |
| `STUDIA_LOG_DIR` | `$ROOT/logs` | Journaux. |
| `STUDIA_SOURCE_DATE_EPOCH` | vide | Horodatage reproductible. |

Valeurs de session live importantes :

```text
username=studia user-fullname=Studia hostname=studia
locales=fr_FR.UTF-8 keyboard-layouts=fr timezone=Europe/Paris
```

---

## 7. Scripts `compile.sh` et `run.sh`

### `compile.sh`

Options principales :

| Option | Effet |
| --- | --- |
| `-h`, `--help` | Aide. |
| `-V`, `--version` | Affiche `VERSION`. |
| `--suite CODE` | Change la suite Debian. |
| `--arch ARCH` | Change l'architecture. |
| `--mirror URL` | Change le miroir principal. |
| `--security-mirror URL` | Change le miroir sécurité. |
| `--output DIR` | Change `dist/`. |
| `--clean` | Nettoie chroot/binary/stages, garde le cache APT. **Défaut.** |
| `--purge` | Nettoie tout, cache APT compris. |
| `--incremental` | Ne nettoie pas ; déconseillé après changement de paquets. |
| `--configure-only` | Configure et nettoie, puis s'arrête avant `lb build`. |
| `--print-config` | Affiche la commande `lb config` complète. |
| `-v`, `--verbose` | Sortie live-build détaillée. |

Le script vérifie aussi la présence de `sudo` et s'élève en root. Il rend les
artefacts de `dist/` et `logs/` à l'utilisateur appelant via `SUDO_UID` /
`SUDO_GID`.

### `compil.bat`

Lanceur Windows équivalent à `./compile.sh` :

- exige `docker` dans le `PATH`, un daemon joignable et le mode conteneurs
  Linux ; sinon il affiche une erreur explicite ;
- construit l'image `studia-builder:trixie` depuis
  `scripts/docker/Dockerfile` (cache Docker réutilisé) ;
- monte le dépôt sur `/workspace` avec `-w /workspace` et transmet les
  arguments `%*` à `./compile.sh` ;
- transmet les variables `STUDIA_*` définies sur l'hôte, sauf
  `STUDIA_OUTPUT_DIR` et `STUDIA_LOG_DIR`, qui restent dans `dist/` et `logs/`
  de la copie de build avant d'être recopiés sur l'hôte ;
- calcule `SOURCE_DATE_EPOCH` depuis Git sur l'hôte si nécessaire ;
- laisse `scripts/docker/entrypoint.sh` copier les sources dans `/build`,
  normaliser les fins de ligne, exécuter le build et recopier les artefacts.
- monte le volume Docker `studia-build-trixie` sur `/build` afin que
  `--incremental` et `--configure-only` puissent conserver l'état entre les
  lancements, sans créer de fichiers temporaires dans le dépôt.
- purge du volume les artefacts de `dist/` absents de l'hôte pour éviter de
  restaurer des ISO supprimées, sans recopier les ISO de l'hôte dans `/build`.

Le conteneur tourne en root et avec `--privileged`, car live-build monte des
systèmes de fichiers virtuels dans son chroot. Le lien `studia-latest.iso` peut
ne pas être copié sur Windows : l'ISO versionnée reste la référence.

### `run.sh`

- Refuse de s'exécuter en root.
- Cherche la dernière ISO dans `dist/`, puis à la racine.
- Utilise KVM si `/dev/kvm` est lisible/inscriptible, sinon TCG.
- Choisit 4 Gio de RAM si l'hôte en a au moins 8, sinon 2 Gio, sinon 1,5 Gio.
- Choisit jusqu'à 4 vCPU, au minimum 2.
- Détecte OVMF pour UEFI ; sinon BIOS.
- Peut créer un disque qcow2, activer OpenGL, l'audio, un affichage headless.
- Ne jamais lancer avec `sudo`.

Options :

```text
--iso CHEMIN
--ram MIO
--cpus N
--disk [CHEMIN]
--disk-size TAILLE
--uefi | --bios
--gl
--display gtk|sdl|spice|none
--headless
--audio
--snapshot
--persist
--no-kvm
--  (arguments transmis à QEMU)
```

---

## 8. Modèle GNOME ultra-minimal

### Pourquoi `gnome-session` n'est pas installé

Le métapaquet Debian `gnome-session` dépend de `xdg-desktop-portal-gnome`, qui
dépend lui-même de `nautilus`, et tire d'autres composants GNOME non désirés.
Nautilus est maintenant installé séparément uniquement comme dépendance de
Desktop Icons NG.

Studia installe donc :

- `gnome-session-bin` (moteur de session) ;
- `gnome-session-common` (units systemd utilisateur, cibles, configuration) ;
- `gnome-shell`, `gdm3`, `gnome-settings-daemon`, `gnome-control-center` ;
- ses propres fichiers de session dans `config/includes.chroot/usr/share/`.

### Épingle APT

`config/archives/00-studia-minimal.pref.chroot` :

```text
Package: gnome-session
Pin: release *
Pin-Priority: -1
```

- Le suffixe `.chroot` limite l'épingle au système de construction.
- Elle empêche APT de choisir `gnome-session` comme alternative de la
  dépendance de `gdm3`.
- Elle n'est **pas** copiée dans l'ISO finale.
- `gnome-terminal` fournit `x-terminal-emulator`, ce qui satisfait l'alternative
  de `gdm3`.

### Fichiers de session fournis

| Fichier | Rôle |
| --- | --- |
| `usr/share/gnome-session/sessions/gnome.session` | `[GNOME Session]` avec les `RequiredComponents` (Shell + SettingsDaemon). |
| `usr/lib/systemd/user/gnome-session@gnome.target.d/gnome.session.conf` | Drop-in qui `Wants=` les cibles SettingsDaemon et `Requires=org.gnome.Shell.target`. |
| `usr/share/wayland-sessions/gnome.desktop` | Session Wayland visible dans GDM. |
| `usr/share/xsessions/gnome-xorg.desktop` | Session Xorg de secours. |

`DesktopNames=GNOME` est volontaire. `desktop-file-validate` signale cette clé
comme non standard, mais les fichiers Debian l'utilisent aussi ; ne pas la
supprimer sans raison.

### dconf système

- Profil : `etc/dconf/profile/user`
  ```text
  user-db:user
  system-db:local
  ```
- Valeurs : `etc/dconf/db/local.d/00-studia-defaults`.
- Compilation : hook `0200-studia-dconf.hook.chroot` → `dconf update`.
- Les valeurs sont des **défauts** : une valeur modifiée par l'utilisateur
  gagne.
- Les extensions activées sont Dash-to-Dock (`dash-to-dock@micxgx.gmail.com`)
  et Desktop Icons NG (`ding@rastersoft.com`).
- Les favoris pointent uniquement vers `org.gnome.Terminal.desktop`.

### GDM et session live

- `gdm3/daemon.conf` active la connexion automatique de `studia`.
- `gdm3/greeter.dconf-defaults` définit logo, bannière et fond d'écran GDM.
- `live-config` crée l'utilisateur `studia` au démarrage.
- `sudoers.d/studia` donne `NOPASSWD: ALL`, permissions 0440.
- Les modifications de la session live sont éphémères, sauf disque/persistance.

### Packages volontairement absents

Ne pas les réintroduire sans demande explicite et sans revoir la documentation :

- `gnome`, `gnome-core`, `gnome-session` ;
- `xdg-desktop-portal-gnome` ;
- `firefox-esr`, `chromium`, `libreoffice*` ;
- `gnome-software`, `flatpak`, `gnome-text-editor`, `gedit` ;
- `gnome-calculator`, `gnome-maps`, `gnome-weather`, `gnome-clocks`,
  `gnome-calendar`, `gnome-contacts` ;
- `evince`, `totem`, `rhythmbox`, `eog`, `shotwell`, `cheese` ;
- `gnome-disk-utility`, `gnome-system-monitor`, `gnome-logs`, `baobab`,
  `seahorse`, `dconf-editor` ;
- `cups`, `cups-pk-helper`, `system-config-printer-common`, `simple-scan` ;
- `gvfs`, `gvfs-backends`, `gnome-user-docs`, `yelp` ;
- `gnome-bluetooth-sendto` (transfert de fichiers Bluetooth) ;
- `fwupd`, `gnome-remote-desktop`, `iio-sensor-proxy`, `switcheroo-control`,
  `bolt`.

`gnome-control-center` reste présent : c'est le panneau de configuration
système, pas une application utilisateur ajoutée.

---

## 9. Ajouter, retirer ou vérifier un paquet

### Ajouter

1. Vérifier que le paquet existe dans `trixie` et la bonne section APT.
2. L'ajouter dans la liste adaptée :

   ```sh
   echo "nom-du-paquet" >> config/package-lists/apps.list.chroot
   ```

   Utiliser `base.list.chroot` pour un outil système, `desktop.list.chroot` pour
   un composant de bureau, `apps.list.chroot` pour une application
   utilisateur.

3. Si le paquet a besoin d'un Recommends pour fonctionner, l'ajouter
   explicitement : les Recommends ne sont pas installés.
4. Reconstruire :

   ```sh
   ./compile.sh --clean
   ```

5. Vérifier dans `dist/studia-*-amd64.packages`.

### Retirer

1. Supprimer la ligne de la liste.
2. Vérifier qu'aucun autre paquet ne dépend d'elle.
3. Reconstruire avec `--clean` ou `--purge`.
4. Vérifier les paquets réellement présents.

### Vérifier une résolution de dépendances

Dans un chroot trixie ou après `--configure-only` :

```sh
sudo chroot chroot apt-get -s install nom-du-paquet
sudo chroot chroot apt-cache policy nom-du-paquet
sudo chroot chroot apt-cache rdepends nom-du-paquet
```

Une simulation avec Recommends désactivés doit être préférée :

```sh
apt-get -o APT::Install-Recommends=false \
        -o APT::Get::Install-Recommends=false \
        -o APT::Install-Suggests=false \
        -s install $(grep -hvE '^\s*(#|$)' config/package-lists/*.list.chroot)
```

Les paquets `firmware-*` et les microcodes viennent de `non-free-firmware` ; une
simulation qui n'a que `main` échouera sur ces noms, ce n'est pas un bug.

### Pièges

- Ne pas ajouter `gnome-core` ou `gnome` pour « avoir GNOME » : Studia liste
  déjà les composants nécessaires.
- Ne pas ajouter `xdg-desktop-portal-gnome` : il tire Nautilus.
- Ne pas ajouter `gnome-bluetooth-sendto` si l'objectif est de rester minimal ;
  `bluez` suffit pour l'appairage via GNOME Paramètres.
- Ne pas activer `STUDIA_APT_RECOMMENDS=true` sans réévaluer l'ensemble des
  paquets et la documentation.
- Ne pas oublier `libgl1-mesa-dri` : il est tiré transitivement, mais une
  suppression de dépendance peut casser Wayland/Xorg.

---

## 10. Modifier l'interface GNOME

### Valeurs dconf

Fichier principal :

```text
config/includes.chroot/etc/dconf/db/local.d/00-studia-defaults
```

Après modification :

```sh
./compile.sh --clean
```

Test dans une session live :

```sh
gsettings get org.gnome.desktop.interface color-scheme
gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'
gsettings reset org.gnome.desktop.interface color-scheme
```

### Thèmes, icônes, polices

- Thème GTK : `gtk-theme` dans `00-studia-defaults`.
- Icônes : `icon-theme`, fourni par `papirus-icon-theme`.
- Polices : `font-name`, `document-font-name`, `monospace-font-name`,
  `titlebar-font` ; paquets dans `fonts.list.chroot`.
- Extensions GNOME Shell : Dash-to-Dock et DING sont activées. Pour ajouter
  une autre extension, installer son paquet et ajouter son UUID à
  `enabled-extensions`.
- Les applications libadwaita suivent `color-scheme` et `accent-color`, pas
  `gtk-theme`.

### Fond d'écran et logo

- Fond : `config/includes.chroot/usr/share/backgrounds/studia/studia-wallpaper.svg`.
- Logo : `usr/share/icons/hicolor/scalable/apps/studia-logo.svg` et
  `usr/share/pixmaps/studia-logo.svg`.
- GDM : `etc/gdm3/greeter.dconf-defaults`.
- Amorçage : `config/bootloaders/splash.svg`.

Les URI du fond sont référencées dans `00-studia-defaults` et
`greeter.dconf-defaults`. Si un fichier est renommé, mettre à jour les deux.

### Favoris et extensions

```text
[org/gnome/shell]
favorite-apps=['org.gnome.Terminal.desktop']
enabled-extensions=['dash-to-dock@micxgx.gmail.com', 'ding@rastersoft.com']
```

ne pas ajouter d'anciennes entrées (`firefox-esr.desktop`,
`libreoffice-writer.desktop`, etc.) : ces fichiers `.desktop` n'existent pas
dans l'image. Nautilus est installé pour DING, mais n'est pas épinglé comme
favori.

---

## 11. Ajouter un service, un script ou une fonctionnalité

### Hook chroot

- Emplacement : `config/hooks/live/NNNN-studia-nom.hook.chroot`.
- Exécutable : `chmod +x`.
- Commencer par `#!/bin/sh` et `set -e`.
- Être idempotent si possible.
- Ne pas dépendre d'un réseau non garanti.
- Tester la syntaxe : `sh -n fichier`.
- Conserver un préfixe numérique cohérent : `0100` configuration de base,
  `0200` dconf, `0300` nettoyage. Un nouveau hook métier peut s'insérer avant
  le nettoyage.

### Service systemd

- Fichier unit dans `config/includes.chroot/etc/systemd/system/` ou
  `usr/lib/systemd/system/`.
- Activer dans un hook avec `systemctl enable`.
- Vérifier avec `systemctl status` dans la session live.

### Service utilisateur

- Placer l'unité dans `config/includes.chroot/usr/lib/systemd/user/` ou
  `etc/systemd/user/`.
- L'activer dans un hook utilisateur ou via `systemctl --user enable`.

### Script CLI

- Binaire dans `config/includes.chroot/usr/local/bin/`.
- `chmod 0755` dans l'include ou via un hook.
- Pas d'entrée `.desktop` si l'outil doit rester invisible.
- `studia-info` est l'exemple de référence.

### Entrée de menu

- Fichier `.desktop` dans `config/includes.chroot/usr/share/applications/`.
- `update-desktop-database` est déjà exécuté par le hook `0100`.
- `Icon=studia-logo` si l'entrée utilise le logo Studia.
- Ne pas ajouter d'entrée pour une application absente.

### Démarrage graphique

- Utiliser un fichier `.desktop` dans
  `config/includes.chroot/etc/xdg/autostart/`.
- Éviter les scripts bloquants ; utiliser un service systemd si possible.

### Premier démarrage

- Un service oneshot avec marqueur dans `/run` (tmpfs) est préférable.
- Ne pas stocker d'état persistant dans une session live non persistante.

---

## 12. Documentation : quoi mettre à jour

| Si vous modifiez… | Mettre à jour… |
| --- | --- |
| Version, suite, architecture, dépendances | `README.md` |
| Liste de paquets, Recommends, dépôts APT | `README.md`, `docs/logiciels.md` |
| dconf, thèmes, polices, favoris, GDM | `docs/interface.md`, `README.md` |
| Hooks, services, scripts, persistance | `docs/fonctionnalites.md` |
| Erreurs fréquentes, QEMU, session | `docs/depannage.md` |
| Sélection de session, GDM, GNOME minimal | `README.md`, `docs/logiciels.md`, `docs/depannage.md` |
| Identité visuelle, README embarqué | `README.md`, `config/includes.chroot/usr/share/doc/studia/README.md` |
| Lanceur Windows, Docker, fins de ligne | `README.md`, `AGENT.md`, `docs/depannage.md` |
| Structure du dépôt | `README.md`, `AGENT.md` |

Règles de cohérence :

- ne pas affirmer qu'une application est installée si elle ne l'est pas ;
- ne pas documenter `gnome-core` comme installé ;
- ne pas promettre impression, scan, Flatpak, GNOME Software ou d'autres
  extensions tant qu'ils ne sont pas réellement présents ;
- préciser que Nautilus est une dépendance de Desktop Icons NG et que Terminal
  est le seul favori du dock ;
- référencer le bon chemin dconf : `00-studia-defaults` (pas `00-studia`).

---

## 13. Validation avant de conclure

### 13.1 Syntaxe

```sh
bash -n compile.sh
bash -n run.sh
bash -n scripts/lib/common.sh
bash -n scripts/docker/entrypoint.sh
bash -n config/includes.chroot/usr/local/bin/studia-info
for h in config/hooks/live/*.hook.chroot; do sh -n "$h"; done
```

`compil.bat` est un script `cmd.exe` : il n'est pas couvert par `bash -n`.
Le tester sous Windows avec `compil.bat --print-config` ou `compil.bat --help`.

### 13.2 dconf

```sh
tmp="$(mktemp -d)"
mkdir -p "$tmp/local.d" "$tmp/greeter.d"
cp config/includes.chroot/etc/dconf/db/local.d/00-studia-defaults "$tmp/local.d/"
cp config/includes.chroot/etc/gdm3/greeter.dconf-defaults "$tmp/greeter.d/"
dconf compile "$tmp/local.db" "$tmp/local.d"
dconf compile "$tmp/greeter.db" "$tmp/greeter.d"
rm -rf "$tmp"
```

Vérifier que l'UUID Dash-to-Dock est activé et que les réglages utilisent les
clés définies dans son schéma installé.

### 13.3 Fichiers de session

```sh
ls -l config/includes.chroot/usr/share/wayland-sessions/gnome.desktop
ls -l config/includes.chroot/usr/share/xsessions/gnome-xorg.desktop
ls -l config/includes.chroot/usr/share/gnome-session/sessions/gnome.session
ls -l config/includes.chroot/usr/lib/systemd/user/gnome-session@gnome.target.d/gnome.session.conf
```

`desktop-file-validate` peut signaler `DesktopNames` : c'est attendu et
conforme aux fichiers Debian. Ne pas « corriger » cette clé sans vérifier.

### 13.4 `lb config` sans build

```sh
tmp="$(mktemp -d)"
cp -a config "$tmp/"
cp VERSION "$tmp/"
cd "$tmp"
cmd="$(cd /chemin/vers/Studia && ./compile.sh --print-config | tail -n 1)"
eval "$cmd"
```

Le `tail -n 1` est important : `--print-config` affiche d'abord `cd <dépôt>`.
L'objectif est de vérifier que `lb config` retourne 0 et que les includes/archives
sont trouvés.

### 13.5 Vérification des paquets

Après un build :

```sh
grep -x "gnome-terminal" dist/studia-*-amd64.packages
grep -x "gdm3" dist/studia-*-amd64.packages
grep -x "gnome-session-bin" dist/studia-*-amd64.packages
grep -x "gnome-shell-extension-desktop-icons-ng" dist/studia-*-amd64.packages
grep -x "nautilus" dist/studia-*-amd64.packages

# Doivent être absents de l'image minimale
grep -x "gnome-session" dist/studia-*-amd64.packages
grep -x "firefox-esr" dist/studia-*-amd64.packages
grep -x "libreoffice-writer" dist/studia-*-amd64.packages
grep -x "gnome-software" dist/studia-*-amd64.packages
grep -x "flatpak" dist/studia-*-amd64.packages
```

Les premiers doivent être présents ; les derniers doivent être absents.

### 13.6 Build complet et test

```sh
./compile.sh --clean
./run.sh
```

Depuis Windows, avec Docker Desktop :

```bat
compil.bat --clean
```

Pour un test UEFI explicite :

```sh
./run.sh --uefi
```

Pour un test BIOS :

```sh
./run.sh --bios
```

### 13.7 Definition of done

Une modification est terminée si :

- [ ] les fichiers concernés sont cohérents avec l'architecture ci-dessus ;
- [ ] les scripts passent `bash -n` / `sh -n` ;
- [ ] le cas échéant, `compil.bat` et l'image Docker ont été testés sous Windows ;
- [ ] les fichiers dconf compilent ;
- [ ] `lb config` retourne 0 ;
- [ ] les paquets ajoutés/retirés sont justifiés et documentés ;
- [ ] aucune application utilisateur indésirable n'a été réintroduite ;
- [ ] la documentation est synchronisée ;
- [ ] `git status` ne contient pas d'artefact de build ;
- [ ] un build complet et/ou un test QEMU a été effectué si possible.

---

## 14. Dépannage rapide

### Le build échoue

1. Lire `logs/build-*.log`.
2. Vérifier les dépendances : `lb`, `debootstrap`, `xorriso`,
   `squashfs-tools`, `cpio`, `syslinux`, `grub-efi-amd64-bin`, `ovmf`.
3. Vérifier l'espace disque : au moins 15 Gio libres, 20 Gio recommandés.
4. En cas de doute : `./compile.sh --purge`.
5. Vérifier que `config/hooks/live/*.hook.chroot` sont exécutables.

### Un paquet est introuvable

- Vérifier `trixie`, la section (`main`, `contrib`, `non-free`,
  `non-free-firmware`) et `amd64`.
- Les firmwares viennent de `non-free-firmware`.
- Certains paquets changent de nom entre Debian.

### Un composant manque dans la session

Les Recommends sont désactivés : ajouter explicitement le paquet requis.
Vérifier aussi que le paquet n'a pas été retiré par l'épingle
`gnome-session`.

### La session GNOME ne démarre pas

```sh
systemctl status gdm3
journalctl -b -u gdm3 --no-pager
dpkg -l gnome-session-bin gnome-session-common gnome-shell gdm3
ls -l /usr/share/wayland-sessions/gnome.desktop
ls -l /usr/share/xsessions/gnome-xorg.desktop
ls -l /usr/share/gnome-session/sessions/gnome.session
```

Tester la session Xorg depuis la roue dentée de GDM, ou :

```sh
sudo systemctl restart gdm3
```

### dconf ne s'applique pas

```sh
cat /etc/dconf/profile/user
ls -l /etc/dconf/db/local.d/
ls -l /etc/dconf/db/local
dconf read /org/gnome/desktop/interface/color-scheme
gsettings get org.gnome.desktop.interface color-scheme
```

Le hook `0200-studia-dconf` doit avoir exécuté `dconf update`. Une valeur
utilisateur déjà modifiée gagne sur le défaut système.

### QEMU

- Ne pas lancer en root.
- `Could not access KVM` : ajouter l'utilisateur au groupe `kvm` puis se
  reconnecter.
- UEFI impossible : installer `ovmf`.
- Écran noir : essayer `--bios`, `--gl` ou augmenter `--ram`.
- `--headless` nécessite la console série.

### Build incrémental incohérent

Un changement de paquet, de hook ou d'include peut être ignoré en mode
incrémental. Utiliser `./compile.sh --clean` ou `--purge`.

---

## 15. Conventions de code et de style

- Encodage UTF-8, fins de ligne LF, newline final. Les scripts Windows
  `*.bat`/`*.cmd` sont en UTF-8 sans BOM et en CRLF (voir `.editorconfig`).
- Indentation de 2 espaces (voir `.editorconfig`).
- Shell : `#!/usr/bin/env bash` pour les scripts utilisateur, `#!/bin/sh` pour
  les hooks chroot ; `set -Eeuo pipefail` pour les scripts bash complexes.
- Commentaires en français, explicites sur le « pourquoi ».
- Préférer les variables `STUDIA_*` pour la configuration.
- Ne pas mettre de logique métier dans `compile.sh` : utiliser les listes,
  includes et hooks.
- Ne pas dupliquer les valeurs : `scripts/build.conf` est la source de vérité.
- Les chemins d'include doivent rester sous `config/includes.chroot/` ou
  `config/includes.binary/`.
- Les noms de hooks doivent rester triables et explicites.

---

## 16. Git, artefacts et état du dépôt

- `git status` doit rester propre hors modifications volontaires.
- Ne pas committer : `auto/`, `binary/`, `cache/`, `chroot/`, `dist/`,
  `logs/`, `local/`, les ISO, les fichiers générés.
- `.gitignore` couvre aussi les sauvegardes, fichiers temporaires et métadonnées
  système.
- Les sources à versionner comprennent : scripts, `config/` (hors généré),
  `templates/`, `docs/`, assets, `README.md`, `AGENT.md`, `VERSION`, `LICENSE`.
- Les clés publiques APT et paquets maison placés dans `config/archives/` ou
  `config/packages*` restent versionnables.
- Si un fichier suivi a été supprimé par l'utilisateur, ne pas le restaurer
  sans demande : vérifier le contexte.

---

## 17. Limites connues et choix assumés

- Pas d'installateur graphique : l'ISO est live.
- Pas de GNOME Software ni de Flatpak. Nautilus est présent uniquement comme
  dépendance de Desktop Icons NG.
- Pas d'impression ni de scan configurés (CUPS absent).
- Dash-to-Dock et Desktop Icons NG sont les seules extensions GNOME activées.
- Pas de `gnome-bluetooth-sendto` : l'appairage Bluetooth reste possible via
  GNOME Paramètres, mais pas l'envoi de fichiers Bluetooth.
- Pas de `xdg-desktop-portal-gnome` : le portail GTK est utilisé.
- `gnome-control-center` est conservé comme panneau système.
- `gnome-terminal` est le seul favori ; Nautilus soutient les opérations sur le bureau.
- Les firmwares Wi-Fi/GPU sont inclus, mais le support matériel dépend du
  noyau et du firmware.
- La reproductibilité est forte mais pas bit-à-bit stricte sans miroir Debian
  figé.

---

## 18. Aide-mémoire

```sh
# Build
./compile.sh
./compile.sh --clean
./compile.sh --purge
./compile.sh --configure-only
./compile.sh --print-config
STUDIA_SUITE=bookworm ./compile.sh --clean

# Build Windows via Docker
compil.bat
compil.bat --clean
compil.bat --purge --verbose
compil.bat --print-config

# Test
./run.sh
./run.sh --uefi
./run.sh --bios
./run.sh --disk
./run.sh --headless

# Nettoyage manuel
sudo lb clean --all
sudo lb clean --purge

# Vérification
bash -n compile.sh
sh -n config/hooks/live/0100-studia-basics.hook.chroot
dconf compile /tmp/test.db config/includes.chroot/etc/dconf/db/local.d
grep -x "gnome-terminal" dist/studia-*-amd64.packages

# Dans la session live
studia-info
gsettings get org.gnome.shell favorite-apps
sudo apt update
```

---

## 19. Résumé mental pour un agent pressé

1. **Studia = Debian trixie + GNOME ultra-minimal + live-build.**
2. **Une seule app utilisateur : GNOME Terminal.**
3. **Recommends désactivés → tout ajouter explicitement.**
4. **`gnome-session` est épinglé à -1 → session fournie par Studia.**
5. **dconf système → `00-studia-defaults` compilé par le hook 0200.**
6. **Toute modification de paquets/hooks/includes → `./compile.sh --clean`.**
7. **Documentation en français et synchronisée.**
8. **Valider syntaxe + dconf + `lb config` avant de conclure.**
9. **Ne pas committer les artefacts.**
10. **En cas de doute, lire `README.md` puis `docs/`.**
11. **Windows → `compil.bat`** : il vérifie Docker, construit l'image et
    délègue le pipeline à `compile.sh`.
