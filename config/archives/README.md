# Dépôts APT supplémentaires

Ce dossier contient l'épingle `00-studia-minimal.pref.chroot`, qui exclut le
métapaquet `gnome-session` pendant le build et évite ses composants GNOME
supplémentaires. Desktop Icons NG installe Nautilus séparément comme
dépendance nécessaire aux icônes de bureau. Les dépôts supplémentaires peuvent
être ajoutés ici.

live-build copie chaque fichier de `config/archives/` dans le chroot selon son
suffixe :

| Fichier | Destination dans l'image |
| --- | --- |
| `mon-depot.list.chroot` | `/etc/apt/sources.list.d/mon-depot.list` |
| `mon-depot.list.binary` | `/etc/apt/sources.list.d/mon-depot.list` (côté binaire seulement) |
| `80-mon-depot.pref.chroot` | `/etc/apt/preferences.d/80-mon-depot` |
| `99-mon-depot.conf.chroot` | `/etc/apt/apt.conf.d/99-mon-depot` |
| `ma-cle.gpg.key.chroot` | clé publique importée dans le trousseau APT |

Exemple de dépôt supplémentaire (à créer ici, puis rebuild complet) :

```text
deb [signed-by=/usr/share/keyrings/mon-depot.gpg] https://exemple.org/debian trixie main
```

Après ajout, lancer :

```sh
./compile.sh --clean
```

Les dépôts ajoutés ici restent actifs dans le système installé si le fichier
est suffixé `.list.chroot`. Pour un dépôt réservé à la construction, utiliser
`.list.chroot` puis le supprimer dans un hook, ou préférer un hook APT dédié.

Voir `docs/logiciels.md` pour la procédure complète.
