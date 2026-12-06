# Studia

Studia est une distribution Linux live basée sur Debian et le bureau GNOME.

- Version : voir `/etc/studia-version` ou `studia-info`
- Dépôt : https://github.com/cyprien63/Studia
- Documentation de construction : `docs/` dans le dépôt
- Session live : utilisateur `studia`, sudo sans mot de passe
- Langue : français (fr_FR.UTF-8), clavier français
- Horloge : Europe/Paris, format 24 h

## Commandes utiles

```sh
studia-info                 # résumé du système
sudo apt update             # mettre à jour les index
sudo apt install paquet     # installer un logiciel
```

Studia est volontairement ultra-minimal : GNOME Terminal est la seule
application utilisateur préinstallée. Les composants système du bureau
(GNOME Paramètres, terminal, outils d'administration) restent disponibles.

Les modifications d'une session live ne sont pas conservées après extinction,
sauf si un disque ou une persistance a été configuré au lancement.
