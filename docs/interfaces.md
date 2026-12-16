# Interfaces entre gameplay (A) et visuels (B)

> Contrat entre les deux rôles. Ajoute une ligne **avant** d'utiliser une nouvelle interface.
> Avec Unreal : délégués C++ `DECLARE_DYNAMIC_MULTICAST_DELEGATE_*`. **A émet, B réagit**, B ne modifie jamais l'état du jeu.
> Lignes « proposé » : à confirmer quand le code existe.

| Nom (événement / signal / animation) | Émis par | Utilisé par | Données | Notes |
|---|---|---|---|---|
| `OnWeaponFired` | A | B (anim, recul, son, VFX) | arme, mode de tir, origine, direction | proposé |
| `OnProjectileImpact` | A | B (décal, étincelles, son) | point, normale, matière, arme | proposé |
| `OnEnemyDamaged` | A | B (sang, blessure localisée, son) | monstre, os touché, point, direction, dégâts | proposé |
| `OnLimbSevered` | A | B (moignon, gerbe, membre physique) | monstre, os, direction, force | proposé |
| `OnEnemyKilled` | A | B (mort, dissolve, son) | monstre, cause, arme, exécution ou non | proposé |
| `OnPlayerMoveState` | A | B (caméra, anim, son) | état (course, Élan, Glissade, saut mural, Chaîne), vitesse | proposé |
| `OnParry` | A | B (flash, hitstop, son) | projectile, réussi ou non | proposé |
| `OnPlayerDamaged` | A | B (écran, son, vibration) | dégâts, direction, santé restante | proposé |
| `OnHarvest` | A | B (braises, son) | position, soin | proposé |
| `OnStyleEvent` | A | B (texte Liturgie) | nom de l'action, points | proposé |
| `OnStyleRankChanged` | A | B (HUD, musique) | ancien rang, nouveau rang | proposé |
| `OnTensionPhase` | A | B (lumière, musique, silence) | phase (calme, approche, pic, répit) | proposé |
