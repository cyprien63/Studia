Studia — distribution Linux live basée sur Debian et GNOME
=========================================================

Ce support contient une image ISO hybride amorçable en BIOS (Legacy) et en
UEFI. Elle peut être gravée sur un DVD ou écrite sur une clé USB.

Écriture sur une clé USB (remplacer /dev/sdX par le périphérique correct) :

    sudo dd if=studia-*.iso of=/dev/sdX bs=4M status=progress oflag=sync

ATTENTION : cette commande efface toutes les données du périphérique cible.

Démarrage :
  - BIOS/UEFI : choisir le support dans le menu de démarrage.
  - Le menu propose « Live » et « Live (failsafe) ».
  - Session live : utilisateur « studia », sudo sans mot de passe.
  - Clavier français, langue française, fuseau Europe/Paris.
  - Les modifications ne sont pas conservées après extinction, sauf disque
    persistant configuré explicitement (voir la documentation du projet).

Documentation et code source :
    https://github.com/cyprien63/Studia

Vérification de l'image :
    sha256sum -c studia-*.iso.sha256
