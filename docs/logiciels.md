# Ajouter et retirer des logiciels

Ce guide explique comment gérer les paquets Debian, les dépôts APT et les
opérations APT exécutées pendant la construction de l'ISO Studia.

> Après toute modification des paquets ou des dépôts, reconstruisez avec
> `./compile.sh --clean` (ou `--purge` en cas de doute). Un build incrémental
> peut conserver un état incohérent.

---

## 1. Où sont déclarés les paquets

Les paquets sont répartis dans `config/package-lists/` :

| Fichier | Contenu |
| --- | --- |
| `base.list.chroot` | noyau, réseau, stockage, firmware, outils système |
| `desktop.list.chroot` | GNOME ultra-minimal, GDM, session, PipeWire, Bluetooth, énergie, portails XDG |
| `apps.list.chroot` | GNOME Terminal uniquement |
| `fonts.list.chroot` | Inter, JetBrains Mono, Cantarell, DejaVu, Noto Emoji |
| `themes.list.chroot` | Adwaita, Papirus |

Chaque ligne non vide contient un nom de paquet Debian. Les commentaires
commencent par `#`. Les listes sont concaténées par live-build ; un même paquet
peut apparaître dans plusieurs listes sans erreur.

`live-build` ajoute automatiquement dans `live.list.chroot` (fichier généré) :

```text
live-boot
live-config
live-config-systemd
systemd-sysv
```

Ne les ajoutez pas manuellement.

---

## 2. Ajouter un paquet

1. Vérifiez que le paquet existe dans Debian `trixie` :

   ```sh
   curl -fsSL https://packages.debian.org/trixie/amd64/nom-du-paquet >/dev/null \
     && echo "disponible" || echo "introuvable"
   ```

   Ou, dans un chroot déjà construit :

   ```sh
   sudo chroot chroot apt-cache policy nom-du-paquet
   ```

2. Ajoutez le nom dans la liste appropriée :

   ```sh
   echo "votre-paquet" >> config/package-lists/apps.list.chroot
   ```

3. Reconstruisez :

   ```sh
   ./compile.sh --clean
   ```

4. Vérifiez la présence réelle du paquet dans l'image :

   ```sh
   grep -x "votre-paquet" dist/studia-*-amd64.packages
   ```

### Exemple : ajouter un éditeur de code

```sh
echo "code" >> config/package-lists/apps.list.chroot   # si le dépôt Microsoft est configuré
```

Pour un paquet des dépôts Debian, par exemple `geany` :

```sh
echo "geany" >> config/package-lists/apps.list.chroot
./compile.sh --clean
```

---

## 3. Retirer un paquet

Supprimez la ligne de la liste concernée, puis reconstruisez :

```sh
./compile.sh --clean
```

### Recommends désactivés par défaut

Studia construit avec `APT::Install-Recommends "false"` (valeur
`STUDIA_APT_RECOMMENDS=false`). C'est volontaire : sans cela, les métapaquets
GNOME réintroduiraient Firefox, GNOME Software et de nombreuses applications.
Desktop Icons NG dépend explicitement de Nautilus pour les opérations sur le
bureau. **Conséquence : tout composant dont vous avez besoin doit être
listé explicitement** dans l'une des listes de paquets.

Pour réactiver les recommandations (déconseillé pour l'image minimale) :

```sh
STUDIA_APT_RECOMMENDS=true ./compile.sh --purge
```

Pour exclure malgré tout un paquet précis, épinglez-le à priorité négative
dans `config/archives/00-exclusions.pref.chroot` :

```text
Package: paquet-indesirable
Pin: release *
Pin-Priority: -1
```

Vous pouvez aussi le purger après installation dans un hook
`config/hooks/live/0150-studia-remove-apps.hook.chroot` :

```sh
#!/bin/sh
set -e
apt-get purge -y paquet-indesirable
apt-get autoremove -y
```

L'épingle est la méthode la plus propre pour une exclusion définitive ; la
purge est utile pour retirer un paquet sans casser ses dépendances.

### Vérifier ce qui sera installé

Après `./compile.sh --configure-only`, ou dans un chroot existant :

```sh
sudo chroot chroot apt-get -s install $(cat chroot/live-build/config/package-lists/*.list.chroot 2>/dev/null | grep -v '^#' | grep -v '^$' | tr '\n' ' ')
```

Plus simplement, consultez `dist/studia-*-amd64.packages` après le build.

---

## 4. Comprendre les métapaquets GNOME

Studia n'installe volontairement **ni `gnome` ni `gnome-core` ni
`gnome-session`** :

- `gnome` et `gnome-core` dépendent de nombreuses applications (GNOME Software,
  visionneuses, etc.) et recommandent Firefox, GNOME Tour,
  `locales-all`, `network-manager`, etc. ;
- `gnome-session` dépend de `xdg-desktop-portal-gnome`, qui dépend lui-même de
  `nautilus` : l'installer réintroduit le portail GNOME et ses dépendances.

Studia installe donc `gnome-shell`, `gdm3`, `gnome-settings-daemon`,
`gnome-control-center`, `gnome-session-bin`, Dash-to-Dock et Desktop Icons NG.
Cette dernière installe Nautilus comme dépendance nécessaire aux icônes de
bureau, sans installer le métapaquet `gnome-session`. Studia fournit ses
propres définitions de session dans `config/includes.chroot/usr/share/` :

- `gnome-session/sessions/gnome.session` ;
- `wayland-sessions/gnome.desktop` ;
- `xsessions/gnome-xorg.desktop` ;
- `../lib/systemd/user/gnome-session@gnome.target.d/gnome.session.conf`.

Le fichier `config/archives/00-studia-minimal.pref.chroot` épingle
`gnome-session` à priorité négative **pendant le build** pour qu'APT ne le
choisisse pas comme alternative de la dépendance de `gdm3`. Il n'est pas copié
dans l'ISO finale.

Pour revenir à une session GNOME standard avec Nautilus et les portails GNOME :

1. supprimez `config/archives/00-studia-minimal.pref.chroot` ;
2. ajoutez `gnome-session` et `xdg-desktop-portal-gnome` à
   `config/package-lists/desktop.list.chroot` ;
3. supprimez les fichiers de session fournis dans `config/includes.chroot/` ;
4. reconstruisez avec `./compile.sh --purge`.

Pour ajouter une application précise sans changer de modèle, préférez toujours
une ligne dans `apps.list.chroot`.

---

## 5. Dépôts APT supplémentaires

Placez vos fichiers dans `config/archives/`. live-build les copie selon leur
suffixe.

### Sources

| Fichier | Destination |
| --- | --- |
| `mon-depot.list` | `/etc/apt/sources.list.d/mon-depot.list` (chroot et binaire) |
| `mon-depot.list.chroot` | idem, mais supprimé du système binaire final |
| `mon-depot.list.binary` | utilisé uniquement côté binaire |

Exemple `config/archives/mon-depot.list` :

```text
deb [signed-by=/etc/apt/trusted.gpg.d/mon-depot.key.asc] https://exemple.org/debian trixie main
```

Les variables `@DISTRIBUTION@`, `@PARENT_DISTRIBUTION@`, `@ARCHIVE_AREAS@` et
`@PARENT_ARCHIVE_AREAS@` sont remplacées par live-build.

### Clés de signature

| Fichier | Destination |
| --- | --- |
| `mon-depot.key` | `/etc/apt/trusted.gpg.d/mon-depot.key.asc` (clé ASCII) |
| `mon-depot.key.chroot` | idem, supprimé du système final |
| `mon-depot.key.binary` | côté binaire uniquement |

Pour une clé ASCII :

```sh
curl -fsSL https://exemple.org/cle.asc -o config/archives/mon-depot.key
```

Pour une clé binaire GPG, live-build détecte l'absence de `PGP PUBLIC KEY BLOCK`
et la copie avec l'extension `.gpg` :

```sh
curl -fsSL https://exemple.org/cle.gpg -o config/archives/mon-depot.key
```

Adaptez alors `signed-by=/etc/apt/trusted.gpg.d/mon-depot.key.gpg`.

### Préférences et configuration APT

| Fichier | Destination |
| --- | --- |
| `80-mon-depot.pref` | `/etc/apt/preferences.d/80-mon-depot` |
| `80-mon-depot.pref.chroot` | idem, côté chroot seulement |
| `99-mon-depot.conf` | `/etc/apt/apt.conf.d/99-mon-depot` |
| `99-mon-depot.conf.chroot` | idem, côté chroot seulement |
| `mon-depot.auth` | `/etc/apt/auth.conf.d/mon-depot.auth.conf` |

Exemple de pinning pour préférer un dépôt :

```text
Package: *
Pin: origin exemple.org
Pin-Priority: 900
```

### Dépôt local de fichiers `.deb`

| Dossier | Usage |
| --- | --- |
| `config/packages.chroot/` | paquets installés dans le chroot, non conservés côté binaire |
| `config/packages/` | paquets disponibles dans le système binaire |

```sh
cp mon-logiciel_1.0_amd64.deb config/packages.chroot/
echo "mon-logiciel" >> config/package-lists/apps.list.chroot
./compile.sh --clean
```

Les dépendances du `.deb` doivent être satisfaites par les dépôts configurés.

---

## 6. Opérations APT pendant le build

### Hooks APT

Les hooks `config/hooks/live/*.hook.chroot` s'exécutent **après** l'installation
des paquets. Ils peuvent :

- retirer des paquets : `apt-get purge -y ...` ;
- verrouiller des versions : `apt-mark hold ...` ;
- appliquer une configuration : `dpkg-reconfigure -f noninteractive ...` ;
- ajouter un dépôt qui ne doit pas rester dans l'image finale.

Exemple `config/hooks/live/0150-studia-apt.hook.chroot` :

```sh
#!/bin/sh
set -e
export DEBIAN_FRONTEND=noninteractive

apt-mark hold linux-image-amd64
apt-get purge -y paquet-indesirable
apt-get clean
```

Rendez le hook exécutable :

```sh
chmod +x config/hooks/live/0150-studia-apt.hook.chroot
```

### Lignes `!commande` dans les listes

Une ligne commençant par `!` est exécutée dans le chroot pendant l'expansion
des listes, **avant** l'installation des paquets de cette passe :

```text
!echo "deb ... " > /etc/apt/sources.list.d/temporaire.list
```

C'est rarement nécessaire ; préférez `config/archives/`.

### Conditions dans les listes

```text
#if ARCHITECTURE amd64
mon-paquet-amd64
#endif

#nif ARCHITECTURE amd64
mon-paquet-non-amd64
#endif
```

Les variables disponibles sont celles de live-build, par exemple
`LB_ARCHITECTURE`, `LB_DISTRIBUTION`, `LB_ARCHIVE_AREAS`. Les conditions ne
sont pas imbricables.

---

## 7. Reconstruire proprement

| Commande | Effet |
| --- | --- |
| `./compile.sh --clean` | supprime chroot/binary/stages, garde le cache APT |
| `./compile.sh --purge` | supprime aussi le cache APT |
| `sudo lb clean --all` | équivalent manuel au nettoyage standard |
| `sudo lb clean --purge` | équivalent manuel au nettoyage complet |

Après un changement de dépôt, de clé ou de pinning, utilisez `--purge` : le
cache APT peut contenir des index obsolètes.

### Vérifier les paquets réellement installés

```sh
# Liste triée des paquets de l'ISO
grep -v '^#' dist/studia-*-amd64.packages | sort > /tmp/installed.txt

# Vérifier que GNOME Terminal est présent
grep -x "gnome-terminal" /tmp/installed.txt

# Nautilus est requis par Desktop Icons NG
grep -x "gnome-shell-extension-desktop-icons-ng" /tmp/installed.txt
grep -x "nautilus" /tmp/installed.txt

# Vérifier qu'aucune autre application superflue n'a été tirée
grep -x "firefox-esr" /tmp/installed.txt && echo "Firefox présent !" || true
grep -x "libreoffice-writer" /tmp/installed.txt && echo "LibreOffice présent !" || true

# Taille approximative des paquets
du -sh chroot/var/lib/dpkg

# Dans le chroot
sudo chroot chroot dpkg -l | grep -i gnome-terminal
```

---

## 8. Cas concrets

### Ajouter un navigateur (aucun n'est installé par défaut)

Studia ne fournit ni Firefox ni Chromium. Pour en ajouter un :

```sh
echo "firefox-esr" >> config/package-lists/apps.list.chroot
# facultatif : paquet de langue française
echo "firefox-esr-l10n-fr" >> config/package-lists/apps.list.chroot
./compile.sh --clean
```

Remplacez `firefox-esr` par `chromium` si vous préférez Chromium. Vérifiez que
le paquet et son éventuel paquet de langue existent dans `trixie`.

### Ajouter les outils de développement

```sh
cat >> config/package-lists/apps.list.chroot <<'EOF'
build-essential
gdb
python3
python3-pip
python3-venv
EOF
./compile.sh --clean
```

### Ajouter Flatpak (facultatif)

Flatpak n'est pas installé dans l'image minimale. Pour l'ajouter :

```sh
echo "flatpak" >> config/package-lists/base.list.chroot
./compile.sh --clean
```

Ajoutez éventuellement `gnome-software` à `apps.list.chroot` pour une interface
graphique. Les Flatpaks eux-mêmes vivent dans `/var/lib/flatpak` et ne sont pas
inclus dans l'ISO. Pour proposer Flathub au premier démarrage :

```sh
# Dans un hook, si le réseau est disponible pendant le build :
flatpak remote-add --system --if-not-exists flathub \
  https://flathub.org/repo/flathub.flatpakrepo
```

Sinon, documentez la commande pour l'utilisateur et laissez-le l'exécuter dans
la session live. Voir `docs/fonctionnalites.md` pour un service de premier
démarrage.

---

## 9. En cas de problème

- **Paquet introuvable** : vérifiez la suite (`trixie`), la section
  (`main`, `contrib`, `non-free`, `non-free-firmware`) et l'architecture.
- **Conflit de dépendances** : testez dans le chroot avec
  `apt-get -s install paquet`, puis `apt-get -f install`.
- **Le paquet n'apparaît pas** : le build a peut-être échoué avant l'étape
  d'installation ; consultez `logs/build-*.log`.
- **Un composant manque** : les *Recommends* sont désactivés, ajoutez-le
  explicitement dans une liste (voir la section Recommends ci-dessus).

Voir aussi [`depannage.md`](depannage.md).
