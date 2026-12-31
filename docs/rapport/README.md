# Rapport de soutenance

Ce dossier contient le générateur du rapport Word `Rapport_EduPlatform.docx`.

| Fichier | Rôle |
|---|---|
| `content.mjs` | Tout le texte du rapport (outils, méthodes, tableaux, description des pages) |
| `build_report.mjs` | Mise en page Word (page de titre, sommaire, figures, cadres de captures) |
| `make_diagrams.py` | Dessine les deux schémas d'architecture (`figures/*.png`) avec Pillow |
| `captures/` | Captures d'écran des pages (une image par page, voir ci-dessous) |

## Régénérer le rapport

```powershell
cd docs/rapport
npm install              # une seule fois (installe la bibliothèque docx)
node build_report.mjs    # écrit Rapport_EduPlatform.docx
python make_diagrams.py  # seulement si les schémas changent
```

## Ajouter les captures d'écran

Déposer une image `.png` ou `.jpg` dans `captures/`, nommée comme la page, puis relancer
`node build_report.mjs` : l'image remplace automatiquement le cadre « Capture d'écran à insérer ».
Les captures de l'application mobile sont insérées plus étroites (format téléphone).

Noms attendus (34 pages) :

- `web-accueil`
- `web-explorer`
- `web-detail-cours`
- `web-connexion`
- `web-inscription`
- `web-contact`
- `web-cgu`
- `web-confidentialite`
- `web-lecture`
- `web-test-qcm`
- `web-certificat`
- `web-profil`
- `web-progression`
- `web-activite`
- `web-notifications`
- `web-recommandations`
- `web-assistant`
- `web-paiement`
- `instructeur-espace`
- `instructeur-cours`
- `admin-tableau-de-bord`
- `admin-cours-a-valider`
- `admin-utilisateurs`
- `admin-avis`
- `admin-audit`
- `mobile-connexion`
- `mobile-catalogue`
- `mobile-detail-cours`
- `mobile-lecture`
- `mobile-test`
- `mobile-progression`
- `mobile-notifications`
- `mobile-instructeur`
- `mobile-admin`

Les informations de la page de titre (nom, encadrant, établissement, date) sont à compléter dans
`content.mjs` (section `meta`) ou directement dans Word : elles sont surlignées en jaune.
