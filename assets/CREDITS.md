# Origine et licences des assets

| Asset | Origine | Licence |
|---|---|---|
| `modeles/*.glb` | Fabriqués pour le jeu par les scripts de `modeles/source/` (Blender en Python, `bpy` 5.3.1) | Projet |
| `modeles/source/humain.npz` (corps, vêtements et chaussures de `worker.glb`, `technician.glb`, `saboteur.glb`) | Ressources de base de [MakeHuman](https://static.makehumancommunity.org/about/license.html), Data Collection AB, Joel Palmius, Jonas Hauquier, reprises du paquet npm [`ara3d-data` 1.4.0](https://www.npmjs.com/package/ara3d-data) par `modeles/source/extraire_humain.py`, puis adaptées | CC0 1.0 |
| `textures/bruit_usure.png` | Fabriquée pour le jeu par `modeles/source/bruit.py` | Projet |
| `ui/icones/*.png` | Photos des modèles du jeu, par `ui/outils/render_icons.tscn` | Projet |
| `illustrations/**/*.png` (écran titre, 5 journaux, 3 fins) | Images générées par IA avec ChatGPT le 2026-12-23 par Delixima, sur demandes écrites par Claude B | Conditions d'OpenAI. À vérifier avant une sortie, avec les règles de Steam sur les images générées par IA |
| `illustrations/fins/` (`final_coexistence`, `final_door`, `village_trusted`, `union_feared`, `city_trusted`) | Images générées par IA avec ChatGPT le 2026-12-24 par Delixima, sur demandes écrites par Claude B ; `final_door` et `union_feared` recadrées en 16:9 | Conditions d'OpenAI. À vérifier avant une sortie, avec les règles de Steam sur les images générées par IA |
| `polices/barlow_condensed_semibold.ttf` | [Barlow Condensed](https://github.com/jpt/barlow), The Barlow Project Authors, via Google Fonts | OFL 1.1 |
| `polices/atkinson_hyperlegible_next.ttf` | [Atkinson Hyperlegible Next](https://github.com/googlefonts/atkinson-hyperlegible-next), ses auteurs, via Google Fonts | OFL 1.1 |
| `polices/atkinson_hyperlegible_mono.ttf` | [Atkinson Hyperlegible Mono](https://github.com/googlefonts/atkinson-hyperlegible-next-mono), ses auteurs, via Google Fonts | OFL 1.1 |

Les textes de licence sont à côté des polices. Toute ressource ajoutée se note ici avec son lien, son auteur et sa licence.
