# Personnaliser l'interface GNOME

Studia applique ses réglages par défaut via **dconf système**, et non via des
scripts `gsettings` exécutés à la connexion. Résultat : les valeurs sont
disponibles dès l'ouverture de session, pour tous les profils, et l'utilisateur
peut toujours les remplacer.

Principes :

1. les valeurs par défaut vivent dans
   `config/includes.chroot/etc/dconf/db/local.d/` ;
2. le profil `/etc/dconf/profile/user` déclare la base `local` ;
3. le hook `0200-studia-dconf.hook.chroot` exécute `dconf update` pendant le
   build ;
4. une valeur modifiée par l'utilisateur est stockée dans sa base personnelle
   et gagne sur la valeur système.

Fichier principal :

```text
config/includes.chroot/etc/dconf/db/local.d/00-studia
```

Après modification :

```sh
./compile.sh --clean
```

---

## 1. Tester une valeur sans reconstruire

Dans la session live, `gsettings` écrit dans la base **utilisateur** : c'est
parfait pour essayer, mais ce n'est pas persistant après extinction.

```sh
# Lire
gsettings get org.gnome.desktop.interface color-scheme

# Essayer
gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'

# Revenir à la valeur système
gsettings reset org.gnome.desktop.interface color-scheme
```

Pour reproduire le comportement du build dans une session de test :

```sh
sudo cp /chemin/00-studia /etc/dconf/db/local.d/
sudo dconf update
dconf read /org/gnome/desktop/interface/color-scheme
```

`dconf read` lit la valeur compilée ; `gsettings get` lit la valeur effective
pour l'utilisateur courant.

Sauvegarder / restaurer les réglages d'un utilisateur :

```sh
dconf dump /org/gnome/ > ~/gnome-backup.dconf
dconf load /org/gnome/ < ~/gnome-backup.dconf
```

Réinitialiser tous les réglages GNOME de l'utilisateur :

```sh
dconf reset -f /org/gnome/
```

---

## 2. Thème clair / sombre et couleur d'accent

GNOME 48 gère le sombre via `color-scheme`, pas via un thème `Adwaita-dark`
séparé.

```text
[org/gnome/desktop/interface]
color-scheme='prefer-dark'      # default | prefer-dark | prefer-light
accent-color='blue'             # blue, teal, green, yellow, orange, red, pink, purple, slate, brown
```

Après changement, vérifiez avec :

```sh
gsettings get org.gnome.desktop.interface accent-color
```

Les couleurs d'accent s'appliquent aux applications libadwaita (GTK4) et à GNOME
Shell récent. Les applications GTK3 peuvent ignorer certaines nuances.

---

## 3. Thèmes GTK, icônes et curseurs

### Installer un thème depuis Debian

Ajoutez le paquet dans `config/package-lists/themes.list.chroot`, par exemple :

```text
arc-theme
yaru-theme-gtk
```

Puis définissez le nom exact du thème (le nom du dossier dans
`/usr/share/themes/`) :

```text
[org/gnome/desktop/interface]
gtk-theme='Arc-Dark'
```

Liste des thèmes disponibles dans la session :

```sh
ls /usr/share/themes
```

### Icônes

```text
[org/gnome/desktop/interface]
icon-theme='Papirus-Dark'
```

Icônes installées par Studia : `Papirus`, `Papirus-Dark`, `Papirus-Light`,
`Adwaita`, `Yaru`. Vérifiez :

```sh
ls /usr/share/icons
```

### Curseurs

```text
[org/gnome/desktop/interface]
cursor-theme='Adwaita'
```

Pour un curseur supplémentaire, installez le paquet ou copiez le thème dans
`config/includes.chroot/usr/share/icons/`.

### Thème GNOME Shell

Le thème de la coquille (barre supérieure, menu) n'est pas couvert par
`gtk-theme`. Il faut l'extension `user-theme`, installée par Studia
(`gnome-shell-extension-user-theme`).

1. Copiez le thème dans
   `config/includes.chroot/usr/share/themes/MonTheme/gnome-shell/`.
2. Activez l'extension :

   ```text
   [org/gnome/shell]
   enabled-extensions=['user-theme@gnome-shell-extensions.gcampax.github.com']
   ```

3. Définissez le nom du thème :

   ```text
   [org/gnome/shell/extensions/user-theme]
   name='MonTheme'
   ```

4. Reconstruisez et testez.

Tous les thèmes GNOME Shell ne sont pas compatibles avec GNOME 48. Un thème
incompatible peut provoquer une session vide ou des erreurs JavaScript : testez
toujours dans QEMU et gardez une entrée de secours.

### GTK4 / libadwaita

Les applications modernes (Nautilus, GNOME Text Editor, GNOME Software…)
utilisent libadwaita : elles suivent `color-scheme` et `accent-color`, et
ignorent largement `gtk-theme`. Un thème GTK3 personnalisé n'aura donc pas
d'effet global. Pour aller plus loin, utilisez un thème compatible libadwaita
ou l'extension `Gradience` (non fournie par défaut).

---

## 4. Polices

Studia installe Inter, JetBrains Mono, Cantarell, DejaVu, Liberation et Noto
Color Emoji.

```text
[org/gnome/desktop/interface]
font-name='Inter 11'
document-font-name='Inter 11'
monospace-font-name='JetBrains Mono 11'

[org/gnome/desktop/wm/preferences]
titlebar-font='Inter Bold 11'
```

Vérifier une police :

```sh
fc-match Inter
fc-match 'JetBrains Mono'
fc-list | grep -i inter
```

Ajouter une police :

```sh
cp MaPolice.ttf config/includes.chroot/usr/share/fonts/truetype/ma-police/
```

Le hook `0100-studia-basics` exécute `fc-cache -f`. Pour une police fournie par
un paquet Debian (`fonts-*`), ajoutez simplement le paquet.

---

## 5. Fond d'écran et écran de verrouillage

Fichier actuel :

```text
config/includes.chroot/usr/share/backgrounds/studia/studia-wallpaper.svg
```

Remplacez-le par votre image (SVG, PNG ou JPEG). Une résolution de
2560 × 1440 convient à la plupart des écrans. Conservez le même chemin, ou
adaptez les URI :

```text
[org/gnome/desktop/background]
picture-uri='file:///usr/share/backgrounds/studia/studia-wallpaper.svg'
picture-uri-dark='file:///usr/share/backgrounds/studia/studia-wallpaper.svg'
picture-options='zoom'
primary-color='#141428'
secondary-color='#0b0b14'
color-shading-type='solid'

[org/gnome/desktop/screensaver]
picture-uri='file:///usr/share/backgrounds/studia/studia-wallpaper.svg'
picture-options='zoom'
primary-color='#141428'
secondary-color='#0b0b14'
color-shading-type='solid'
```

- `picture-uri` : fond en mode clair ;
- `picture-uri-dark` : fond en mode sombre ;
- `picture-options` : `zoom`, `scaled`, `stretched`, `centered`, `spanned`,
  `wallpaper` ;
- les couleurs `primary`/`secondary` servent de dégradé ou de fond uni.

L'écran de verrouillage suit `org.gnome.desktop.screensaver` (ou, sur certaines
versions, le fond du bureau). Studia définit les deux pour rester cohérent.

### Écran de connexion GDM

`config/includes.chroot/etc/gdm3/greeter.dconf-defaults` contrôle le logo, le
bandeau et le fond de l'écran de connexion :

```text
[org/gnome/login-screen]
logo='/usr/share/icons/hicolor/scalable/apps/studia-logo.svg'
banner-message-enable=true
banner-message-text='Bienvenue sur Studia — session live'

[org/gnome/desktop/background]
picture-uri='file:///usr/share/backgrounds/studia/studia-wallpaper.svg'
picture-uri-dark='file:///usr/share/backgrounds/studia/studia-wallpaper.svg'
picture-options='zoom'
```

GDM compile ce fichier au démarrage via `/usr/share/gdm/generate-config`. Pour
tester dans une session live (attention : cela recharge GDM et ferme la
session) :

```sh
sudo /usr/share/gdm/generate-config
sudo systemctl restart gdm3
```

---

## 6. Disposition des fenêtres et barre supérieure

Boutons de fenêtre :

```text
[org/gnome/desktop/wm/preferences]
button-layout='appmenu:minimize,maximize,close'
```

- ce qui précède `:` est à gauche du titre ;
- ce qui suit `:` est à droite ;
- valeurs classiques : `close`, `minimize,maximize,close`,
  `appmenu:minimize,maximize,close`, `:minimize,maximize,close`.

Horloge :

```text
[org/gnome/desktop/interface]
clock-format='24h'
clock-show-weekday=true

[org/gnome/desktop/calendar]
show-weekdate=true
```

---

## 7. Applications favorites du tableau de bord

Les identifiants sont les noms de fichiers `.desktop` de
`/usr/share/applications/`. Studia utilise :

```text
[org/gnome/shell]
favorite-apps=['firefox-esr.desktop', 'org.gnome.Nautilus.desktop', 'org.gnome.Terminal.desktop', 'libreoffice-writer.desktop', 'org.gnome.TextEditor.desktop', 'org.gnome.Software.desktop']
```

Trouver l'identifiant d'une application :

```sh
ls /usr/share/applications/*.desktop
grep -l "Nom de l'application" /usr/share/applications/*.desktop
```

Tester immédiatement :

```sh
gsettings set org.gnome.shell favorite-apps \
  "['firefox-esr.desktop', 'org.gnome.Nautilus.desktop']"
```

---

## 8. Extensions GNOME Shell

Studia installe :

- `gnome-shell-extension-appindicator` — icônes de barre d'état (UUID
  `ubuntu-appindicators@ubuntu.com`) ;
- `gnome-shell-extension-user-theme` — thèmes GNOME Shell (UUID
  `user-theme@gnome-shell-extensions.gcampax.github.com`) ;
- `gnome-shell-extension-manager` — interface graphique de gestion.

Activer une extension par défaut :

```text
[org/gnome/shell]
enabled-extensions=['ubuntu-appindicators@ubuntu.com', 'user-theme@gnome-shell-extensions.gcampax.github.com']
```

Trouver l'UUID d'une extension installée :

```sh
gnome-extensions list
ls /usr/share/gnome-shell/extensions/
```

Activer / désactiver dans la session :

```sh
gnome-extensions enable blur-my-shell@aunetx
gnome-extensions disable blur-my-shell@aunetx
```

Installer une extension supplémentaire via Debian :

```sh
echo "gnome-shell-extension-caffeine" >> config/package-lists/desktop.list.chroot
```

Puis ajoutez son UUID dans `enabled-extensions`. Les extensions issues du site
extensions.gnome.org s'installent dans `~/.local/share/gnome-shell/extensions/`
et ne sont pas incluses dans l'ISO par défaut.

**Compatibilité** : une extension prévue pour GNOME 46/47 peut ne pas
fonctionner sous GNOME 48. Vérifiez la version déclarée :

```sh
grep -o '"shell-version"[^]]*]' \
  /usr/share/gnome-shell/extensions/<uuid>/metadata.json
```

En cas de session cassée, démarrez en mode secours ou désactivez l'extension
depuis un TTY :

```sh
gsettings set org.gnome.shell enabled-extensions "[]"
```

---

## 9. Connexion automatique et utilisateur

`config/includes.chroot/etc/gdm3/daemon.conf` :

```ini
[daemon]
AutomaticLoginEnable=true
AutomaticLogin=studia
InitialSetupEnable=false
```

- `AutomaticLogin` doit correspondre au nom créé par live-config
  (`username=` dans `STUDIA_BOOTAPPEND_LIVE`) ;
- `InitialSetupEnable=false` évite l'assistant de premier démarrage, déjà
  neutralisé par le marqueur
  `config/includes.chroot/etc/skel/.config/gnome-initial-setup-done`.

Pour désactiver la connexion automatique, passez
`AutomaticLoginEnable=false` et reconstruisez.

---

## 10. Réglages divers utiles

### Économiseur d'écran et veille

```text
[org/gnome/desktop/session]
idle-delay=uint32 600          # secondes avant blank, 0 = jamais

[org/gnome/desktop/screensaver]
lock-enabled=true
lock-delay=uint32 300

[org/gnome/settings-daemon/plugins/power]
sleep-inactive-ac-type='nothing'
sleep-inactive-battery-type='nothing'
sleep-inactive-ac-timeout=0
sleep-inactive-battery-timeout=0
```

Studia désactive la mise en veille pour une session live : éviter une
suspension imprévue sur clé USB.

### Touchpad

```text
[org/gnome/desktop/peripherals/touchpad]
tap-to-click=true
two-finger-scrolling-enabled=true
natural-scroll=true
```

### Clavier

```text
[org/gnome/desktop/input-sources]
sources=[('xkb', 'fr')]
```

Pour ajouter une variante ou une option :

```text
sources=[('xkb', 'fr'), ('xkb', 'us')]
xkb-options=['terminate:ctrl_alt_bksp', 'compose:rctrl']
```

### Mise à l'échelle (HiDPI)

```text
[org/gnome/desktop/interface]
text-scaling-factor=1.25
```

Pour la mise à l'échelle fractionnaire (GNOME 48) :

```text
[org/gnome/mutter]
experimental-features=['scale-monitor-framebuffer']
```

À tester : certains pilotes et sessions Wayland/Xorg se comportent différemment.

### Luminosité nocturne

```text
[org/gnome/settings-daemon/plugins/color]
night-light-enabled=true
night-light-schedule-automatic=true
night-light-temperature=uint32 3700
```

---

## 11. Logo, icônes et identité visuelle

| Élément | Fichier |
| --- | --- |
| Logo principal | `config/includes.chroot/usr/share/icons/hicolor/scalable/apps/studia-logo.svg` |
| Copie pixmaps | `config/includes.chroot/usr/share/pixmaps/studia-logo.svg` |
| Fond d'écran | `config/includes.chroot/usr/share/backgrounds/studia/studia-wallpaper.svg` |
| Écran d'amorçage | `config/bootloaders/splash.svg` |
| Logo GDM | référencé dans `/etc/gdm3/greeter.dconf-defaults` |
| Entrée `studia-info` | `config/includes.chroot/usr/share/applications/studia-info.desktop` |

Si vous renommez le logo, mettez à jour :

- `Icon=studia-logo` dans les fichiers `.desktop` ;
- `logo=` dans `greeter.dconf-defaults` ;
- les captures ou scripts éventuels.

Formats acceptés : SVG recommandé pour les icônes, PNG/SVG/JPEG pour le fond.

---

## 12. Checklist interface

- [ ] Les valeurs sont dans `local.d/00-studia` (pas dans un script de login).
- [ ] `./compile.sh --clean` a été relancé.
- [ ] Les thèmes et polices référencés existent réellement dans l'image.
- [ ] L'extension Shell est compatible avec GNOME 48.
- [ ] La session GNOME démarre en Wayland **et** en Xorg si possible.
- [ ] L'écran de connexion affiche le bon logo et le bon fond.
- [ ] Les favoris pointent vers des fichiers `.desktop` existants.
- [ ] Le contraste et la lisibilité sont corrects en clair et en sombre.

Voir aussi [`fonctionnalites.md`](fonctionnalites.md) et
[`depannage.md`](depannage.md).
