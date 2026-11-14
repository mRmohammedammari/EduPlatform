# -*- coding: utf-8 -*-
"""Pour chacun des 13 cours du seed : inscription, lecture du QCM par l'API,
soumission des bonnes reponses du seed, controle du score (attendu 100 %).

Verifie aussi que l'API ne divulgue jamais la bonne reponse au client."""
import json
import os
import sys
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from langues import LANGUES
from web import WEB
from compiles import COMPILES

API = "http://localhost:5053"
COURSES = LANGUES + WEB + COMPILES


def appel(methode, chemin, corps=None, jeton=None):
    donnees = json.dumps(corps).encode("utf-8") if corps is not None else None
    req = urllib.request.Request(API + chemin, data=donnees, method=methode)
    req.add_header("Content-Type", "application/json")
    if jeton:
        req.add_header("Authorization", "Bearer " + jeton)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            texte = r.read().decode("utf-8")
            return r.status, (json.loads(texte) if texte else None)
    except urllib.error.HTTPError as e:
        texte = e.read().decode("utf-8")
        try:
            return e.code, json.loads(texte)
        except Exception:
            return e.code, texte


_, auth = appel("POST", "/api/auth/login",
                {"email": "student2@eduplatform.com", "password": "Student123!"})
jeton = auth["token"] if isinstance(auth, dict) and "token" in auth else None
if not jeton:
    print("Connexion student2 impossible :", auth)
    sys.exit(2)

_, catalogue = appel("GET", "/api/courses")
par_titre = {c["title"]: c["id"] for c in catalogue}

echecs = []
lignes = []
for cle, titre, categorie, niveau, duree, desc, modules, questions in COURSES:
    cid = par_titre.get(titre)
    if not cid:
        echecs.append("%s : absent du catalogue" % titre)
        continue

    statut, _ = appel("POST", "/api/courses/%s/enroll" % cid, jeton=jeton)
    if statut not in (200, 400):  # 400 = deja inscrit
        echecs.append("%s : inscription HTTP %s" % (titre, statut))
        continue

    statut, recues = appel("GET", "/api/tests/%s" % cid, jeton=jeton)
    items = recues if isinstance(recues, list) else (recues or {}).get("questions", [])
    if statut != 200 or len(items) != len(questions):
        echecs.append("%s : %s question(s) recue(s) pour %d attendues (HTTP %s)"
                      % (titre, len(items), len(questions), statut))
        continue

    if any("correctAnswer" in it for it in items):
        echecs.append("%s : la bonne reponse est exposee au client" % titre)

    attendues = {q[0]: q[2] for q in questions}
    options_seed = {q[0]: q[1] for q in questions}
    reponses = {}
    for it in items:
        texte = it["text"]
        if texte not in attendues:
            echecs.append("%s : question inconnue \"%s\"" % (titre, texte))
            continue
        if list(it["options"]) != list(options_seed[texte]):
            echecs.append("%s : options alterees pour \"%s\"" % (titre, texte))
        reponses[it["id"]] = attendues[texte]

    statut, res = appel("POST", "/api/tests/%s/submit" % cid, {"answers": reponses}, jeton)
    if statut != 200 or res.get("percentage") != 100 or not res.get("passed"):
        echecs.append("%s : score inattendu %s (HTTP %s)" % (titre, res, statut))
        continue

    lignes.append("  ok  %-38s %d/%d" % (titre, res["score"], res["maxScore"]))

print("\n".join(lignes))
print()
if echecs:
    print("ECHECS (%d) :" % len(echecs))
    for e in echecs:
        print("  -", e)
    sys.exit(1)
print("%d cours verifies, QCM a 100 %%, aucune bonne reponse exposee." % len(lignes))
