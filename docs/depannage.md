# Dépannage

Ce guide couvre les problèmes les plus fréquents : build, dépendances, cache,
configuration, démarrage QEMU et session live.

Réflexe n°1 : **lire le journal**.

```sh
ls -lt logs/ | head
tail -n 100 logs/build-*.log
grep -nE "^(E:|error|Erreur)|failed|Failed" logs/build-*.log | tail -n 50
```

Réflexe n°2 : **reproduire avec une configuration propre**.

```sh
./compile.sh --purge --verbose
```

---

## 1. Le build échoue immédiatement

### `lb: command not found`

```sh
sudo apt update
sudo apt install live-build
lb --version
```

### `Root privileges needed` / `E: Root privileges needed!`

`compile.sh` élève normalement les droits avec `sudo -E`. Si vous appelez
`lb` directement :

```sh
sudo lb config ...
sudo lb build
```

Ne lancez pas `lb build` avec `sudo` depuis un environnement où `$HOME` ou
`$PATH` sont exotiques ; restez dans le dépôt.

### `sudo: command not found` / `sudo` absent

Installez `sudo` sur l'hôte, ou lancez `compile.sh` en root (déconseillé mais
possible). `run.sh`, en revanche, ne doit jamais tourner en root.

### Dépendance manquante

Le script vérifie `lb`, `debootstrap`, `xorriso`, `mksquashfs`, `cpio`, `wget`,
`rsync`, `file`, `sed`, `awk`, `grep`, `tee`. Installez la liste complète :

```sh
sudo apt install live-build debootstrap xorriso squashfs-tools \
  mtools dosfstools e2fsprogs parted gdisk rsync cpio file \
  syslinux syslinux-common isolinux grub-pc-bin grub-efi-amd64-bin \
  wget curl git make zip unzip xz-utils zstd \
  qemu-system-x86 qemu-utils ovmf
```

Sous Windows, ces outils sont fournis par l'image construite par `compil.bat` :
inutile de les installer localement.

### Option inconnue de `lb config`

```text
E: Unknown option: --ignore-system-defaults
```

Votre `live-build` est trop ancien. Mettez-le à jour :

```sh
sudo apt update
sudo apt install --only-upgrade live-build
lb --version
```

Si votre distribution ne fournit pas de version récente, construisez depuis
Debian `trixie` ou utilisez le dépôt Debian.

### Espace disque insuffisant

Un build GNOME complet demande au moins **15 à 20 Gio** libres (davantage avec
le cache APT).

```sh
df -h .
du -sh cache chroot binary dist 2>/dev/null
```

Libérez de l'espace puis :

```sh
./compile.sh --purge
```

### Le script s'arrête avant `lb build`

Utilisez `--configure-only` pour isoler la configuration :

```sh
./compile.sh --configure-only --verbose
```

Puis inspectez :

```sh
cat config/binary
cat config/chroot
cat config/common
```

### Docker Desktop sous Windows

`compil.bat` vérifie Docker avant de compiler. Messages fréquents :

| Message | Cause et solution |
| --- | --- |
| `Docker est introuvable dans le PATH` | Installez Docker Desktop, rouvrez le terminal, vérifiez `where docker`. |
| `le daemon ne répond pas` | Démarrez Docker Desktop et attendez le statut `Engine running`. |
| `pas en mode conteneurs Linux` | Menu Docker Desktop, puis `Switch to Linux containers`. |
| Code 125 au lancement | Partage de fichiers : autorisez le lecteur du dépôt dans Docker Desktop, Settings, Resources, File sharing. |
| Build très lent | Évitez OneDrive et les partages réseau ; le premier build télécharge l'image, les suivants utilisent le cache. |
| `ln: failed to create symbolic link` | Ne lancez pas `./compile.sh` directement dans le montage Windows ; `compil.bat` construit dans `/build` puis recopie `dist/`. |
| Scripts Bash en CRLF | `compil.bat` normalise les copies CRLF→LF ; évitez de builder directement sur le montage. |

Pour inspecter ou reconstruire l'image :

```bat
docker image inspect studia-builder:trixie
docker run --rm studia-builder:trixie lb --version
docker build --no-cache -f scripts\docker\Dockerfile -t studia-builder:trixie scripts\docker
```

Les journaux restent dans `logs/` : ils sont recopiés depuis le conteneur même
si le build échoue. Le lien `dist/studia-latest.iso` peut manquer sous Windows ;
utilisez l'ISO versionnée.

---

## 2. Problèmes de paquets

### `E: Unable to locate package X`

1. Vérifiez le nom exact et la suite :

   ```sh
   curl -fsSL https://packages.debian.org/trixie/amd64/X >/dev/null \
     && echo OK || echo "introuvable dans trixie"
   ```

2. Vérifiez que la section est activée (`main`, `contrib`, `non-free`,
   `non-free-firmware`). Studia les active via
   `STUDIA_ARCHIVE_AREAS` dans `scripts/build.conf`.
3. Vérifiez l'architecture (`amd64`).
4. Certains paquets changent de nom entre Debian. Exemple : `dnsutils` est
   devenu `bind9-dnsutils`, `libncurses5-dev` est remplacé par
   `libncurses-dev`.

Test dans le chroot :

```sh
sudo chroot chroot apt-cache search mot-cle
sudo chroot chroot apt-cache policy nom-du-paquet
```

### Dépendances cassées

Dans le chroot :

```sh
sudo chroot chroot apt-get -f install
sudo chroot chroot dpkg --configure -a
sudo chroot chroot apt-get -s install nom-du-paquet
```

Puis reconstruisez proprement :

```sh
./compile.sh --purge
```

### Conflit de paquets

Le log donne généralement la liste des paquets en conflit. Causes courantes :

- deux thèmes/daemons qui fournissent le même fichier ;
- un paquet fourni par deux dépôts différents ;
- un dépôt tiers qui écrase une version Debian.

Solutions :

- retirez le paquet en trop de la liste ;
- épinglez la version Debian dans `config/archives/*.pref.chroot` :

  ```text
  Package: nom-du-paquet
  Pin: release o=Debian
  Pin-Priority: 990
  ```

- ou installez le paquet tiers dans un hook, après les paquets Debian.

### `dpkg returned an error code`

Un `postinst` a échoué. Cherchez le paquet fautif :

```sh
grep -nB 5 -A 20 "returned an error code" logs/build-*.log
```

Reproduisez dans le chroot :

```sh
sudo chroot chroot dpkg --configure -a
sudo chroot chroot apt-get -f install
```

Un `postinst` qui tente de démarrer un service ou d'accéder au réseau échoue
souvent en chroot : désactivez le service dans un hook ou utilisez
`policy-rc.d`. Exemple de `/usr/sbin/policy-rc.d` :

```sh
#!/bin/sh
exit 101
```

Placez-le dans un hook `0050-studia-policy-rc.hook.chroot` (avant les autres
hooks), avec `chmod +x`.

### Recommends et composants manquants

Studia désactive volontairement les *Recommends* (`STUDIA_APT_RECOMMENDS=false`).
Un composant utile peut donc manquer : ajoutez-le explicitement dans une liste
de paquets. Pour réactiver les Recommends ou exclure un paquet précis, voir
[`logiciels.md`](logiciels.md#recommends-désactivés-par-défaut) : pinning à
`-1`, ou purge dans un hook.

### Firmware absent

Les firmwares Wi-Fi/GPU sont dans `non-free-firmware`. Vérifiez :

```sh
grep -E '^STUDIA_ARCHIVE_AREAS' scripts/build.conf
```

La valeur doit contenir `non-free-firmware` :

```sh
STUDIA_ARCHIVE_AREAS="main contrib non-free non-free-firmware"
```

Puis :

```sh
./compile.sh --purge
```

---

## 3. Hook en échec

Le message typique :

```text
E: config/hooks/live/0100-studia-basics.hook.chroot failed (exit non-zero).
```

1. Trouvez le hook et la commande fautive :

   ```sh
   grep -nA 40 "Executing hook" logs/build-*.log | tail -n 80
   ```

2. Testez le hook dans le chroot :

   ```sh
   sudo chroot chroot /bin/sh
   # dans le chroot :
   sh -x /root/0100-studia-basics.hook.chroot
   ```

3. Causes fréquentes :

   - commande absente (paquet non installé) ;
   - `systemctl enable` d'un service inexistant ;
   - écriture dans un chemin non créé ;
   - `set -e` avec une commande qui retourne 1 sans `|| true` ;
   - `visudo` qui refuse un fichier sudoers mal formé ;
   - `dconf update` sans profil ni base.

4. Corrigez, rendez le hook exécutable, puis :

   ```sh
   chmod +x config/hooks/live/*.hook.chroot
   ./compile.sh --clean
   ```

### `dconf update` échoue

Vérifiez la syntaxe du keyfile :

```sh
sudo chroot chroot dconf update
```

Erreurs classiques :

- section mal orthographiée (`[org/gnome/desktop/interface]`) ;
- chaîne sans guillemets simples ;
- liste mal formée (`['a', 'b']`) ;
- `uint32` manquant pour un entier non signé (ex. `idle-delay`) ;
- clé inexistante dans le schéma : `dconf` accepte, mais GNOME l'ignore.

Testez la clé dans une session :

```sh
gsettings get org.gnome.desktop.session idle-delay
```

---

## 4. Cache, fichiers générés et nettoyage

### Comprendre les dossiers

| Dossier/fichier | Contenu | Supprimable |
| --- | --- | --- |
| `cache/` | paquets `.deb` téléchargés | oui (re-téléchargement) |
| `chroot/` | système en construction | oui |
| `binary/` | arborescence de l'ISO | oui |
| `.build/` | étapes internes live-build | oui |
| `dist/` | ISO et métadonnées finales | oui (artefacts) |
| `logs/` | journaux de build | oui |
| `config/binary`, `config/chroot`, `config/common`, `config/bootstrap`, `config/source` | configuration générée | oui (régénérée) |
| `config/package-lists/live.list.chroot` | liste générée | oui |
| `config/hooks/normal/` | liens vers hooks live-build | oui |
| `config/includes.chroot/etc/{os-release,lsb-release,issue,studia-version}` | fichiers rendus | oui |

### Nettoyages

```sh
# Nettoyage standard (cache APT conservé)
./compile.sh --clean
sudo lb clean --all

# Nettoyage complet (cache APT supprimé)
./compile.sh --purge
sudo lb clean --purge

# Nettoyage manuel radical (dans le dépôt uniquement)
sudo rm -rf cache chroot binary .build source dist logs
rm -f config/binary config/bootstrap config/chroot config/common config/source
rm -f config/package-lists/live.list.chroot
rm -rf config/hooks/normal
find config/hooks/live -maxdepth 1 -type l -delete
```

Ne supprimez jamais `config/package-lists/*.list.chroot` (vos listes),
`config/includes.chroot/`, `config/hooks/live/*.hook.chroot` (vos hooks) ni
`scripts/`.

### Configuration restée « collée »

Symptôme : vous avez changé une option, mais le build utilise l'ancienne.

Cause : live-build mémorise la configuration dans `config/{binary,chroot,...}`.
`compile.sh` les supprime avant chaque `lb config`. Si vous lancez `lb config`
à la main, supprimez-les d'abord :

```sh
rm -f config/binary config/bootstrap config/chroot config/common config/source
lb config ...
```

Vérifiez ensuite :

```sh
grep -E '^LB_(DISTRIBUTION|ARCHITECTURE|BOOTLOADERS|ARCHIVE_AREAS)' config/* | sort
```

### Cache APT corrompu

```sh
sudo lb clean --purge
rm -rf cache
./compile.sh
```

### Le build réutilise d'anciens paquets

`lb clean --all` conserve `cache/packages.*`. Après un changement de dépôt,
de version ou de pinning :

```sh
./compile.sh --purge
```

---

## 5. Erreurs de configuration

### `lb config` échoue sur une valeur

```sh
./compile.sh --print-config
```

La commande affichée est exactement celle exécutée. Copiez-la et testez les
options une par une.

### `--bootloaders` invalide

Valeurs utilisées par Studia :

```text
syslinux grub-efi
```

`grub-pc` n'est pas nécessaire pour une ISO hybride moderne. Si vous voulez
aussi GRUB BIOS :

```sh
STUDIA_BOOTLOADERS="syslinux grub-efi grub-pc" ./compile.sh --clean
```

Vérifiez les paquets hôtes : `syslinux`, `syslinux-common`, `isolinux`,
`grub-pc-bin`, `grub-efi-amd64-bin`.

### Miroir ou suite invalide

```sh
STUDIA_SUITE=trixie ./compile.sh --clean
STUDIA_MIRROR=https://deb.debian.org/debian ./compile.sh --clean
STUDIA_SECURITY_MIRROR=https://security.debian.org/debian-security ./compile.sh --clean
```

Testez le miroir :

```sh
curl -I https://deb.debian.org/debian/dists/trixie/Release
curl -I https://security.debian.org/debian-security/dists/trixie-security/Release
```

### Proxy

Si l'hôte utilise un proxy, exportez-le avant le build :

```sh
export http_proxy=http://proxy:3128
export https_proxy=http://proxy:3128
export no_proxy=localhost,127.0.0.1
./compile.sh --clean
```

Pour le chroot, live-build propage généralement la configuration APT ; sinon
ajoutez `config/archives/99-proxy.conf.chroot` :

```text
Acquire::http::Proxy "http://proxy:3128";
Acquire::https::Proxy "http://proxy:3128";
```

### Horodatage / reproductibilité

```sh
STUDIA_SOURCE_DATE_EPOCH=1767225600 ./compile.sh --purge
```

Si `git log` échoue (dépôt sans commit), `compile.sh` retombe sur la date de
`VERSION`. Vérifiez la valeur dans le journal :

```sh
grep SOURCE_DATE_EPOCH logs/build-*.log
```

---

## 6. L'ISO ne démarre pas

### Vérifier l'image

```sh
cd dist
sha256sum -c studia-*.iso.sha256
file studia-*.iso
ls -lh studia-*.iso
```

Une ISO hybride doit être reconnue comme image de démarrage. Si `file` indique
autre chose, le build a échoué avant l'étape binaire.

### Écriture USB

```sh
sudo dd if=dist/studia-0.4.0-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
sync
```

- vérifiez le périphérique avec `lsblk` (ne vous trompez pas de disque) ;
- utilisez `/dev/sdX`, pas `/dev/sdX1` ;
- une clé trop petite ou défectueuse peut tronquer l'image.

### BIOS / Legacy

- activez le mode Legacy/CSM dans le firmware ;
- désactivez Secure Boot pour le test ;
- vérifiez l'ordre de démarrage.

### UEFI

- l'ISO doit contenir une partition EFI (`grub-efi`) ;
- `run.sh` utilise OVMF s'il est présent (`sudo apt install ovmf`) ;
- si le firmware de la machine refuse l'image, testez `--bios` pour isoler le
  problème ;
- Secure Boot : l'ISO Studia n'est pas signée par défaut. Désactivez Secure
  Boot, ou installez `shim-signed` et `grub-efi-amd64-signed` sur l'hôte de
  build, puis reconstruisez avec `STUDIA_SECURE_BOOT=enable`.

### Écran noir / pas de menu

- testez le mode « failsafe » du menu ;
- ajoutez `nomodeset` au paramètre de démarrage ;
- testez avec `--gl` ou `--bios` dans QEMU ;
- vérifiez le log série :

  ```sh
  ./run.sh --headless -- -serial file:/tmp/studia-serial.log
  tail -f /tmp/studia-serial.log
  ```

---

## 7. Problèmes QEMU

### QEMU absent

```sh
sudo apt install qemu-system-x86 qemu-utils ovmf
```

### `Could not access KVM kernel module`

```sh
ls -l /dev/kvm
groups
sudo usermod -aG kvm "$USER"
# se déconnecter puis se reconnecter
```

Sans KVM, utilisez `--no-kvm` (lent) ou activez la virtualisation dans le BIOS
(`VT-x`/`AMD-V`).

### QEMU très lent

- activez KVM ;
- réduisez `--ram` si la machine est limitée ;
- évitez `--gl` sur un GPU faible ;
- utilisez un disque qcow2 plutôt qu'un fichier brut ;
- fermez les applications lourdes de l'hôte.

### Fenêtre noire ou figée

```sh
./run.sh --bios --ram 4096
./run.sh --gl
./run.sh --display sdl
./run.sh --display none -- -serial mon:stdio
```

Dans la VM, basculez sur un TTY (`Ctrl+Alt+F2`) pour voir les messages noyau.

### « Could not find ROM image » / OVMF introuvable

```sh
ls /usr/share/OVMF/
sudo apt install ovmf
./run.sh --bios      # contournement immédiat
```

### Le disque qcow2 n'apparaît pas

`run.sh --disk` crée le disque et l'attache en virtio (`/dev/vda`). Dans la
session :

```sh
lsblk
sudo dmesg | grep -i virtio
```

Un disque vierge n'est pas formaté : partitionnez-le (`gparted`, `fdisk`) ou
formatez-le (`mkfs.ext4 /dev/vda`). Ce n'est pas de la persistance live (voir
[`fonctionnalites.md`](fonctionnalites.md#9-persistance-live)).

### Audio absent

```sh
./run.sh --audio
```

Vérifiez que PulseAudio/PipeWire tourne sur l'hôte :

```sh
pactl info
```

Dans la VM :

```sh
wpctl status
pactl list short sinks
```

### Souris capturée

`Ctrl+Alt+G` libère la souris. `--display gtk` gère généralement
l'intégration automatique.

### Arrêter proprement

- `Ctrl+C` dans le terminal ;
- ou menu GNOME → Éteindre ;
- ou `Ctrl+Alt+2` puis `quit` dans le moniteur QEMU (si `-monitor` est actif).

---

## 8. Problèmes dans la session live

### GDM ne démarre pas / écran de connexion absent

Dans un TTY (`Ctrl+Alt+F2`) :

```sh
systemctl status gdm3
journalctl -b -u gdm3 --no-pager
systemctl --failed
```

Causes fréquentes :

- pilote graphique absent (firmware/GPU) → testez `nomodeset` ;
- `gdm3` non installé (liste `desktop` erronée) ;
- `gnome-session-bin` absent ou fichiers de session Studia manquants ;
- extension GNOME Shell incompatible (aucune n'est installée par défaut).

### Session GNOME vide ou qui boucle

```sh
journalctl -b --no-pager | grep -iE "gnome-shell|gdm|segfault|crash"
coredumpctl list
```

Vérifiez les définitions de session fournies par Studia :

```sh
ls -l /usr/share/wayland-sessions/gnome.desktop
ls -l /usr/share/xsessions/gnome-xorg.desktop
ls -l /usr/share/gnome-session/sessions/gnome.session
dpkg -l gnome-session-bin
```

Désactivez les extensions :

```sh
gsettings set org.gnome.shell enabled-extensions \
  "['dash-to-dock@micxgx.gmail.com', 'ding@rastersoft.com']"
```

Puis reconnectez-vous. Si le problème persiste, testez une session GNOME
classique (Xorg) depuis l'écran de connexion (roue dentée) ou :

```sh
sudo systemctl restart gdm3
```

### Les réglages dconf ne s'appliquent pas

```sh
dconf read /org/gnome/desktop/interface/color-scheme
gsettings get org.gnome.desktop.interface color-scheme
cat /etc/dconf/profile/user
ls /etc/dconf/db/local.d/
ls -l /etc/dconf/db/local
```

Si la base compilée manque, le hook `0200-studia-dconf` n'a pas tourné ou a
échoué. Reconstruisez et consultez le log.

Rappel : une valeur déjà modifiée par l'utilisateur gagne. Pour revenir au
défaut système :

```sh
gsettings reset org.gnome.desktop.interface color-scheme
```

### Clavier ou langue incorrects

```sh
localectl status
setxkbmap fr
locale
```

Vérifiez les paramètres de démarrage (`keyboard-layouts=fr`, `locales=fr_FR.UTF-8`)
dans `scripts/build.conf`, et les fichiers
`/etc/default/keyboard`, `/etc/default/locale`.

### Réseau absent

```sh
nmcli device status
nmcli connection show
ip a
rfkill list
sudo dmesg | grep -i firmware
```

- firmware manquant → vérifiez `firmware-iwlwifi`, `firmware-realtek`, etc. ;
- interface bloquée → `sudo rfkill unblock all` ;
- NetworkManager arrêté → `sudo systemctl restart NetworkManager` ;
- en QEMU, la carte est en NAT utilisateur : le réseau sortant doit fonctionner
  sans configuration.

### Pas d'espace disque dans la session

La session live utilise un overlay en RAM. Les grosses installations (navigateur,
suite bureautique, Flatpak ajoutés) peuvent saturer.

```sh
df -h
free -h
```

Solutions : augmenter `--ram` dans QEMU, utiliser un disque persistant, ou
installer moins de paquets dans l'image.

### Heure ou fuseau incorrects

```sh
timedatectl
sudo timedatectl set-timezone Europe/Paris
```

Studia configure `Europe/Paris` et `timezone=Europe/Paris` au démarrage. En
QEMU, l'heure peut dériver si l'hôte est mal réglé.

### Plymouth bloqué

Ajoutez `plymouth.enable=0` ou retirez `splash` des paramètres de démarrage
pour voir les messages. Testez le mode failsafe. Depuis Studia 0.4.0, la barre
se complète au moment où Plymouth quitte le démarrage ; si le splash reste
affiché après l'arrivée sur le bureau, vérifiez les journaux du démarrage avec
`journalctl -b`.

---

## 9. Diagnostiquer une ISO sans la démarrer

### Inspecter le contenu

```sh
# Monter l'ISO
sudo mkdir -p /mnt/studia-iso
sudo mount -o loop dist/studia-0.4.0-amd64.iso /mnt/studia-iso
ls -la /mnt/studia-iso
cat /mnt/studia-iso/README.txt
sudo umount /mnt/studia-iso

# Extraire le squashfs
sudo mkdir -p /mnt/studia-root
sudo mount -o loop /mnt/studia-iso/live/filesystem.squashfs /mnt/studia-root
```

### Vérifier les paquets embarqués

```sh
# Composants attendus
grep -x "gdm3" dist/studia-*-amd64.packages
grep -x "gnome-session-bin" dist/studia-*-amd64.packages
grep -x "gnome-terminal" dist/studia-*-amd64.packages
grep -x "gnome-shell-extension-desktop-icons-ng" dist/studia-*-amd64.packages
grep -x "nautilus" dist/studia-*-amd64.packages

# Doivent être absents de l'image minimale
grep -x "gnome-session" dist/studia-*-amd64.packages
grep -x "firefox-esr" dist/studia-*-amd64.packages
```

### Vérifier la configuration du chroot

```sh
sudo chroot chroot ls /etc/dconf/db/local.d/
sudo chroot chroot cat /etc/gdm3/daemon.conf
sudo chroot chroot dconf read /org/gnome/desktop/interface/color-scheme
```

---

## 10. Tout réinitialiser

Procédure de dernier recours, à exécuter **dans le dépôt** :

```sh
# 1. Arrêter un éventuel build
sudo lb clean --purge || true

# 2. Supprimer les artefacts
sudo rm -rf cache chroot binary .build source dist logs

# 3. Supprimer la configuration générée
rm -f config/binary config/bootstrap config/chroot config/common config/source
rm -f config/package-lists/live.list.chroot
rm -rf config/hooks/normal
find config/hooks/live -maxdepth 1 -type l -delete

# 4. Reconstruire
./compile.sh --purge
```

Vos fichiers versionnés (`config/package-lists/*.list.chroot`,
`config/includes.chroot/`, `config/hooks/live/*.hook.chroot`, `scripts/`,
`templates/`, `docs/`) ne sont pas touchés.

### Vérifier l'état du dépôt

```sh
git status
git diff --stat
```

Si un fichier généré apparaît (par exemple `config/includes.chroot/etc/os-release`),
il devrait être couvert par `.gitignore`. Ne le commitez pas.

---

## 11. Obtenir de l'aide

Avant d'ouvrir un ticket sur
<https://github.com/cyprien63/Studia/issues>, rassemblez :

```sh
# Versions
lb --version
qemu-system-x86_64 --version
uname -a
cat /etc/os-release
cat VERSION

# Configuration
./compile.sh --print-config

# Journal (les 200 dernières lignes)
tail -n 200 logs/build-*.log

# Contexte
df -h .
free -h
```

Décrivez :

- la commande exacte lancée ;
- le mode de démarrage (BIOS/UEFI, KVM/TCG) ;
- le message d'erreur complet ;
- ce que vous avez déjà essayé.

Ne joignez jamais de clé privée, de mot de passe ou de données personnelles.

---

## 12. Aide-mémoire

```sh
# Build
./compile.sh --clean
./compile.sh --purge
./compile.sh --configure-only
./compile.sh --print-config
sudo lb build

# Build Windows via Docker
compil.bat --clean
compil.bat --purge --verbose

# Nettoyage
sudo lb clean --all
sudo lb clean --purge

# Test
./run.sh
./run.sh --uefi
./run.sh --bios
./run.sh --headless -- -serial file:serial.log

# Dans la session live
studia-info
systemctl --failed
journalctl -b -xe
dconf read /org/gnome/desktop/interface/color-scheme
nmcli device status
```
