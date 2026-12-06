# Ajouter des fonctionnalités au système

Ce guide explique comment ajouter un script, un service, un réglage système ou
un comportement au démarrage dans l'image Studia.

Deux familles d'emplacements :

| Emplacement | Moment | Usage |
| --- | --- | --- |
| `config/includes.chroot/` | copié après les paquets | fichiers statiques : binaires, unités, configuration |
| `config/hooks/live/*.hook.chroot` | exécuté dans le chroot après les paquets | actions : activer un service, compiler, supprimer, initialiser |
| `config/includes.binary/` | copié à la racine de l'ISO | fichiers visibles sur la clé, sans entrer dans le système |

Après modification :

```sh
./compile.sh --clean
```

---

## 1. Ajouter un outil en ligne de commande

1. Créez le script :

   ```sh
   mkdir -p config/includes.chroot/usr/local/bin
   cat > config/includes.chroot/usr/local/bin/studia-bonjour <<'EOF'
   #!/usr/bin/env bash
   set -euo pipefail
   printf 'Bonjour %s, bienvenue sur Studia !\n' "${USER:-étudiant}"
   EOF
   chmod +x config/includes.chroot/usr/local/bin/studia-bonjour
   ```

2. Reconstruisez :

   ```sh
   ./compile.sh --clean
   ```

3. Dans la session live :

   ```sh
   studia-bonjour
   ```

Le bit exécutable est conservé par live-build lors de la copie des includes.
Vérifiez-le dans Git (`git ls-files -s`) : le mode doit être `100755`.

### Ajouter une entrée de menu

```sh
cat > config/includes.chroot/usr/share/applications/studia-bonjour.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Studia Bonjour
Comment=Afficher un message de bienvenue
Exec=/usr/local/bin/studia-bonjour
Icon=studia-logo
Terminal=true
Categories=Utility;
EOF
```

Pensez à `chmod +x` le script, pas le fichier `.desktop`. Le fichier
`.desktop` doit être en `0644`.

Pour que l'entrée apparaisse immédiatement dans le menu après le build, le hook
`0100-studia-basics` exécute déjà `update-desktop-database`.

---

## 2. Ajouter un service systemd

### Service système au démarrage

`config/includes.chroot/etc/systemd/system/studia-firstboot.service` :

```ini
[Unit]
Description=Studia — initialisation de la session live
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/studia-firstboot
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

`config/includes.chroot/usr/local/sbin/studia-firstboot` :

```sh
#!/bin/sh
set -e

# Marqueur dans /run : réinitialisé à chaque démarrage (tmpfs).
[ -e /run/studia-firstboot-done ] && exit 0
touch /run/studia-firstboot-done

# Actions idempotentes ici.
mkdir -p /home/studia/Documents
chown studia:studia /home/studia/Documents 2>/dev/null || true

echo "[studia] firstboot terminé" >&2
```

Activez le service dans un hook
`config/hooks/live/0400-studia-firstboot.hook.chroot` :

```sh
#!/bin/sh
set -e
systemctl enable studia-firstboot.service
```

Rendez le hook et le script exécutables :

```sh
chmod +x config/hooks/live/0400-studia-firstboot.hook.chroot \
         config/includes.chroot/usr/local/sbin/studia-firstboot
```

> Dans le chroot, `systemctl enable` fonctionne hors ligne : il crée
> uniquement les liens symboliques. Ne lancez jamais `systemctl start` pendant
> le build.

### Vérifier le service

Dans la session live :

```sh
systemctl status studia-firstboot.service
journalctl -u studia-firstboot.service -b
```

En cas d'échec, `systemctl --failed` et `journalctl -xe` donnent la cause.

### Service utilisateur

Pour un service qui tourne dans la session de `studia`, placez-le dans le
squelette du profil :

```text
config/includes.chroot/etc/skel/.config/systemd/user/mon-service.service
```

Créez le lien d'activation dans le squelette :

```sh
mkdir -p config/includes.chroot/etc/skel/.config/systemd/user/default.target.wants
ln -sf ../mon-service.service \
  config/includes.chroot/etc/skel/.config/systemd/user/default.target.wants/mon-service.service
```

Le profil est copié dans `/home/studia` à la création du compte live. Évitez
`systemctl --user enable` dans un hook : aucun bus utilisateur n'existe pendant
le build.

---

## 3. Ajouter une application au démarrage graphique

Placez un fichier `.desktop` dans `/etc/xdg/autostart/` :

```sh
cat > config/includes.chroot/etc/xdg/autostart/studia-accueil.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Studia Accueil
Comment=Message d'accueil de la session
Exec=/usr/local/bin/studia-bonjour
Icon=studia-logo
Terminal=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
```

Pour le désactiver, l'utilisateur peut le retirer via GNOME Tweaks ou
`~/.config/autostart/`. Pour un autostart limité à la session live, préférez un
service `ConditionPathExists` ou un script dans `/etc/skel`.

---

## 4. Ajouter un script de premier démarrage

Le service de la section 2 suffit. Pour un script qui doit s'exécuter une seule
fois **par session** (l'image live étant réinitialisée à chaque boot), utilisez
le marqueur `/run/...` ci-dessus.

Pour un script qui ne doit s'exécuter qu'une fois **par disque persistant**,
utilisez un marqueur dans `/var/lib/studia/` et vérifiez que la persistance est
active :

```sh
#!/bin/sh
set -e
mkdir -p /var/lib/studia
[ -e /var/lib/studia/installe ] && exit 0
# ... opérations lourdes ...
touch /var/lib/studia/installe
```

Sans persistance, `/var/lib` est dans l'overlay en RAM : le marqueur disparaît à
l'extinction, ce qui est le comportement attendu.

---

## 5. Modifier les paramètres de démarrage

Les paramètres du noyau sont définis dans `scripts/build.conf` :

```sh
STUDIA_BOOTAPPEND_LIVE="boot=live components quiet splash \
username=studia user-fullname=Studia hostname=studia \
locales=fr_FR.UTF-8 keyboard-layouts=fr timezone=Europe/Paris"
```

Exemples d'ajouts :

| Paramètre | Effet |
| --- | --- |
| `persistence` | Active la persistance live-boot |
| `ip=dhcp` | Force la configuration réseau au démarrage |
| `nomodeset` | Désactive le KMS (dépannage graphique) |
| `quiet splash` | Masque les messages et affiche Plymouth |
| `loglevel=7` | Journal noyau très verbeux |
| `systemd.unit=multi-user.target` | Démarre sans interface graphique |

Après modification :

```sh
./compile.sh --clean
```

Pour tester un paramètre ponctuellement sans reconstruire, éditez l'entrée au
menu GRUB/Syslinux au démarrage (touche `e` pour GRUB, `Tab` pour Syslinux).

Le mode « failsafe » utilise `STUDIA_BOOTAPPEND_FAILSAFE` : gardez-le minimal
et fonctionnel.

### Renommer l'utilisateur live

L'utilisateur `studia` est référencé dans plusieurs fichiers :

```text
scripts/build.conf                                  (username=, user-fullname=)
config/includes.chroot/etc/sudoers.d/studia         (nom du fichier et contenu)
config/includes.chroot/etc/gdm3/daemon.conf         (AutomaticLogin=)
config/includes.chroot/etc/dconf/db/local.d/00-studia-defaults (favoris, chemins)
config/includes.chroot/etc/skel/                    (profil par défaut)
config/hooks/live/*.hook.chroot                     (références éventuelles)
```

Pour un simple changement d'utilisateur, renommez le fichier sudoers et mettez
à jour `AutomaticLogin` et la liste des groupes dans `build.conf`. Testez
toujours la connexion automatique dans une VM.

---

## 6. Ajouter un module noyau ou un réglage système

### Charger un module au démarrage

`config/includes.chroot/etc/modules-load.d/studia.conf` :

```text
v4l2loopback
```

Le module doit être fourni par un paquet (par exemple
`v4l2loopback-dkms`) ou par le noyau.

### Paramètres de module

`config/includes.chroot/etc/modprobe.d/studia.conf` :

```text
options snd_hda_intel power_save=0
```

### Réglages sysctl

`config/includes.chroot/etc/sysctl.d/99-studia.conf` :

```text
vm.swappiness = 10
fs.inotify.max_user_watches = 524288
```

### Règles udev

`config/includes.chroot/etc/udev/rules.d/99-studia.rules` :

```text
# Exemple : désactiver la mise en veille d'un périphérique USB précis
ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="1234", ATTR{power/control}="on"
```

Testez les règles dans la session live :

```sh
sudo udevadm control --reload-rules
sudo udevadm trigger
udevadm test /sys/class/...
```

---

## 7. Ajouter un paquet maison (`.deb`)

```sh
cp mon-outil_1.0_amd64.deb config/packages.chroot/
echo "mon-outil" >> config/package-lists/apps.list.chroot
./compile.sh --clean
```

Si le paquet n'a pas de dépôt, ses dépendances doivent déjà être présentes.
Vérifiez avec :

```sh
dpkg-deb -I mon-outil_1.0_amd64.deb
```

Pour un paquet réservé au système final mais pas au chroot de build, utilisez
`config/packages/` (voir [`logiciels.md`](logiciels.md)).

---

## 8. Écrire un hook fiable

Un hook est un script exécuté dans le chroot par live-build. Règles :

1. **Shebang explicite** : `#!/bin/sh` ou `#!/bin/bash`.
2. **`set -e`** : un hook qui échoue doit faire échouer le build.
3. **Non interactif** : `export DEBIAN_FRONTEND=noninteractive`.
4. **Idempotent** : le hook peut être rejoué après un build incrémental.
5. **Pas de dépendance au réseau** sauf si vous l'acceptez explicitement.
6. **Chemins absolus** : le hook tourne avec `/` pour racine du chroot.
7. **Nom préfixé par un numéro** : l'ordre d'exécution est alphabétique
   (`0100`, `0200`, `0300`, `0400`…).

Modèle :

```sh
#!/bin/sh
set -e

export DEBIAN_FRONTEND=noninteractive

echo "[studia] mon hook : début"
# ... actions ...
echo "[studia] mon hook : fin"
```

Test manuel dans le chroot après `./compile.sh --configure-only` et une partie
du build, ou après un build complet :

```sh
sudo chroot chroot /bin/sh
# puis, dans le chroot :
/root/0100-studia-basics.hook.chroot
```

Les hooks sont copiés temporairement dans `/root` pendant le build puis
supprimés.

### Déboguer un hook

```sh
# Voir la sortie complète
grep -n "Executing hook" logs/build-*.log
tail -n 100 logs/build-*.log

# Tester une commande isolée
sudo chroot chroot commande --option
```

---

## 9. Persistance live

Par défaut, l'ISO est en lecture seule : toutes les modifications sont dans un
overlay en RAM et disparaissent à l'extinction. Pour conserver des données :

### Persistance live-boot (recommandée)

Sur une clé USB, créez une partition étiquetée `persistence`, formatée en ext4,
contenant un fichier `persistence.conf` :

```sh
sudo mkfs.ext4 -L persistence /dev/sdX2
sudo mount /dev/sdX2 /mnt
echo "/ union" | sudo tee /mnt/persistence.conf
sudo umount /mnt
```

Ajoutez `persistence` aux paramètres de démarrage (`STUDIA_BOOTAPPEND_LIVE`
dans `scripts/build.conf`) ou sélectionnez l'entrée adaptée au menu, puis
reconstruisez.

### Disque de données simple

`run.sh --disk` attache un disque qcow2 vierge. Il n'active pas la persistance
live : c'est un disque de données que vous pouvez partitionner et monter depuis
la session. Les paquets installés et les réglages système restent éphémères.

Pour un vrai test de persistance avec QEMU, préparez une image disque avec une
partition étiquetée `persistence`, puis attachez-la avec `run.sh --disk
chemin.img` et démarrez avec le paramètre `persistence`.

---

## 10. Checklist avant de reconstruire

- [ ] Les fichiers ajoutés sont dans `config/includes.chroot/` au bon chemin.
- [ ] Les scripts et hooks sont exécutables (`chmod +x`).
- [ ] Les unités systemd sont activées dans un hook (ou par `WantedBy` + lien).
- [ ] Aucun fichier ne contient de secret ou de clé privée.
- [ ] Le hook ne dépend pas d'un service démarré.
- [ ] `./compile.sh --clean` est lancé.
- [ ] L'ISO démarre en BIOS **et** en UEFI (`./run.sh --bios`, `./run.sh --uefi`).
- [ ] Le service ou l'outil est testé dans la session live.

Voir aussi [`depannage.md`](depannage.md) et
[`interface.md`](interface.md).
