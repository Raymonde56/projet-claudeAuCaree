"""Écrit data/credits.json (page « Crédits » du jeu) à partir du tableau de assets/audio/CREDITS.md.

    python3 credits.py
"""
import json
from pathlib import Path

AUDIO = Path(__file__).resolve().parent.parent
OUTPUT = AUDIO.parent.parent / "data" / "credits.json"
LICENSES = {
    "CC BY 3.0": ("Enregistrements sous licence CC BY 3.0",
                  "https://creativecommons.org/licenses/by/3.0/\nExtraits coupés, ralentis et mélangés pour le jeu."),
    "CC0": ("Enregistrements du domaine public (CC0)", "Extraits coupés, ralentis et mélangés pour le jeu."),
}
FIXED = [
    {"title": "Instruments des musiques", "note": "MuseScore_General, licence MIT", "entries": [
        {"name": "Frank Wen, Michael Cowgill, S. Christian Collins et autres", "links": ["https://musescore.org"]}]},
    {"title": "Percussions et corneilles", "note": "Échantillons de Sonic Pi, domaine public (CC0)", "entries": [
        {"name": "Auteurs de freesound.org", "links": ["https://sonic-pi.net"]}]},
    {"title": "Polices", "note": "Licence SIL Open Font", "entries": [
        {"name": "Barlow Condensed, Atkinson Hyperlegible Next, Atkinson Hyperlegible Mono", "links": ["https://openfontlicense.org"]}]},
]


def read_rows():
    """Lignes du tableau : (auteur, licence, adresse)."""
    for line in (AUDIO / "CREDITS.md").read_text(encoding="utf-8").splitlines():
        cells = [cell.strip() for cell in line.strip("| ").split("|")]
        if line.startswith("| `") and len(cells) == 5:
            yield cells[1], cells[2], cells[3]


def main():
    sections = []
    for license_name, (title, note) in LICENSES.items():
        authors = {}
        for author, row_license, link in read_rows():
            if row_license == license_name:
                links = authors.setdefault(author, [])
                if link not in links:
                    links.append(link)
        entries = [{"name": name[0].upper() + name[1:] if name.startswith("auteurs") else name, "links": links}
                   for name, links in sorted(authors.items(), key=lambda item: item[0].lower())]
        sections.append({"title": title, "note": note, "entries": entries})
    text = json.dumps({"sections": FIXED[:1] + sections + FIXED[1:]}, ensure_ascii=False, indent="\t")
    OUTPUT.write_text(text + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
