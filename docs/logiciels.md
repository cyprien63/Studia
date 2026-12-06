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
| `desktop.list.chroot` | GNOME, GDM, PipeWire, Bluetooth, impression, Flatpak |
| `apps.list.chroot` | Firefox, LibreOffice, médias, utilitaires GNOME |
| `fonts.list.chroot` | Inter, JetBrains Mono, Cantarell, Noto Emoji |
| `themes.list.chroot` | Adwaita, Papirus, Yaru, Arc |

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

### Attention aux paquets recommandés

Studia construit avec `APT::Install-Recommends "true"` (valeur
`STUDIA_APT_RECOMMENDS=true`). Un paquet retiré de vos listes peut donc revenir
par les *Recommends* d'un métapaquet, par exemple `gnome-core` recommande
`firefox-esr`.

Trois solutions :

**a. Désactiver globalement les recommandations** (puis lister explicitement
tout ce dont vous avez besoin) :

```sh
STUDIA_APT_RECOMMENDS=false ./compile.sh --purge
```

**b. Épingler le paquet à priorité négative** dans
`config/archives/00-exclusions.pref.chroot` :

```text
Package: firefox-esr
Pin: release *
Pin-Priority: -1
```

**c. Purger après installation** dans un hook
`config/hooks/live/0150-studia-remove-apps.hook.chroot` :

```sh
#!/bin/sh
set -e
apt-get purge -y firefox-esr
apt-get autoremove -y
```

La méthode (b) est la plus propre pour une exclusion définitive ; la méthode
(c) est utile pour retirer un paquet sans casser ses dépendances.

### Vérifier ce qui sera installé

Après `./compile.sh --configure-only`, ou dans un chroot existant :

```sh
sudo chroot chroot apt-get -s install $(cat chroot/live-build/config/package-lists/*.list.chroot 2>/dev/null | grep -v '^#' | grep -v '^$' | tr '\n' ' ')
```

Plus simplement, consultez `dist/studia-*-amd64.packages` après le build.

---

## 4. Comprendre les métapaquets

`gnome-core` est un métapaquet : il dépend de GNOME Shell, GDM, Nautilus,
GNOME Software, etc. Il recommande aussi Firefox, GNOME Tour, `locales-all`,
`network-manager` et quelques autres.

Conséquences :

- inutile de lister `gnome-shell`, `gdm3` ou `nautilus` séparément — c'est fait
  ici pour la lisibilité, mais les dépendances suffisent ;
- retirer une application fournie par `gnome-core` peut nécessiter une
  exclusion (voir ci-dessus) ;
- `gnome` (sans `-core`) installe beaucoup plus d'applications : Studia reste
  volontairement sur `gnome-core`.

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

apt-mark hold firefox-esr
apt-get purge -y gnome-maps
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

# Rechercher un paquet
grep -x "firefox-esr" /tmp/installed.txt

# Taille approximative des paquets
du -sh chroot/var/lib/dpkg

# Dans le chroot
sudo chroot chroot dpkg -l | grep -i libreoffice
```

---

## 8. Cas concrets

### Remplacer Firefox par un autre navigateur

```text
# config/archives/00-exclusions.pref.chroot
Package: firefox-esr
Pin: release *
Pin-Priority: -1
```

```sh
echo "chromium" >> config/package-lists/apps.list.chroot
./compile.sh --purge
```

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

### Ajouter un logiciel Flatpak au premier démarrage

Les Flatpaks ne sont pas installés dans l'image (ils vivent dans
`/var/lib/flatpak`). Pour proposer Flathub :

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
- **Le paquet recommandé revient** : voir la section Recommends ci-dessus.

Voir aussi [`depannage.md`](depannage.md).
