# Catalogue de cours : langues et programmation

13 cours gratuits, 52 modules, 52 questions de QCM. Le fichier
`../seed-courses.sql` est **généré** : ne pas l'éditer à la main.

| Fichier | Rôle |
|---|---|
| `langues.py` | Français, Anglais, Allemand |
| `web.py` | HTML, CSS, JavaScript, TypeScript, Python |
| `compiles.py` | C, C++, C#, VB.NET, Java |
| `generate_seed.py` | Vérifie le contenu puis écrit `../seed-courses.sql` |
| `verify_quizzes.py` | Test de bout en bout contre une API en marche |

## Modifier ou ajouter un cours

1. Éditer le fichier `.py` concerné (un cours = un tuple, voir l'en-tête de `langues.py`).
2. Régénérer :

```bash
python scripts/sqlserver/course-catalog/generate_seed.py
```

Le générateur refuse d'écrire si un invariant est violé. Ces règles viennent du
schéma et du code, pas d'un choix de style :

- **Aucune virgule dans une option de QCM** : `Questions.Options` est une chaîne
  jointe par des virgules, donc une virgule couperait l'option en deux.
- **La bonne réponse doit figurer exactement parmi les options.**
- **Seules les balises HTML autorisées par `LessonHtml`** : le SQL est inséré sans
  passer par l'assainisseur de l'API, mais le rendu côté Web l'applique et
  supprimerait silencieusement toute autre balise.
- **La durée du cours égale la somme de ses modules.**

## Charger en base

Idempotent : les identifiants sont déterministes (UUID v5), relancer ne crée
aucun doublon.

```bash
docker cp scripts/sqlserver/seed-courses.sql sqlserver_edu:/tmp/seed-courses.sql
docker exec sqlserver_edu /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$SQLSERVER_SA_PASSWORD" -C -d EduPlatformDB -i /tmp/seed-courses.sql
```

Sous Git Bash sous Windows, préfixer par `MSYS_NO_PATHCONV=1` : sans cela le chemin
`/opt/...` est converti en chemin Windows et la commande échoue.

**Vider ensuite le cache Redis**, sinon les cours n'apparaissent qu'après 10 minutes
(le catalogue est mis en cache et une insertion SQL directe ne l'invalide pas) :

```bash
docker exec redis_edu redis-cli DEL courses:all:v2 courses:categories courses:stats
```

Prérequis : `seed-data.sql` doit avoir été exécuté d'abord (le script réutilise
le compte `instructor@eduplatform.com` comme auteur).

## Vérifier

```bash
PYTHONIOENCODING=utf-8 python scripts/sqlserver/course-catalog/verify_quizzes.py
```

Pour chaque cours : inscription, lecture du QCM par l'API, soumission des bonnes
réponses, contrôle du score de 100 %, et contrôle que la bonne réponse n'est jamais
renvoyée au client. Utilise le compte `student2@eduplatform.com`.

## Pas encore branché

Ces cours ne sont **pas** chargés par `scripts/init-platform.ps1` ni par la CI : il
faut exécuter le script à la main. Voir `docs/HANDOFF.md`.
