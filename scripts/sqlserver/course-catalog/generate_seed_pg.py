#!/usr/bin/env python3
"""Genere le catalogue de cours pour PostgreSQL (scripts/postgres/seed-courses.pg.sql).

Reutilise les donnees et les identifiants deterministes de generate_seed.py :
le script produit est idempotent (un cours existant n'est jamais reinsere).

Usage :
    python generate_seed_pg.py
    psql -U eduplatform -d EduPlatformDB -f ../../postgres/seed-courses.pg.sql
"""
import io
import os
import sys

import generate_seed as base


def lit(texte):
    """Litteral PostgreSQL : l'apostrophe se double (standard_conforming_strings actif)."""
    return "'" + texte.replace("'", "''") + "'"


def generer():
    a = []
    a.append("-- EduPlatform - Catalogue de cours (PostgreSQL).")
    a.append("-- Genere par scripts/sqlserver/course-catalog/generate_seed_pg.py : ne pas editer.")
    a.append("-- %d cours, %d modules, %d questions. Idempotent."
             % (len(base.COURSES),
                sum(len(c[6]) for c in base.COURSES),
                sum(len(c[7]) for c in base.COURSES)))
    a.append("-- Apres execution, videz le cache :")
    a.append("--   docker exec redis_edu redis-cli DEL courses:all:v2 courses:categories courses:stats")
    a.append("")
    a.append("BEGIN;")
    a.append("")
    a.append("CREATE TEMP TABLE seed_author AS")
    a.append("SELECT COALESCE(")
    a.append("    (SELECT \"Id\" FROM \"Users\" WHERE \"Email\" = 'instructor@eduplatform.com'),")
    a.append("    (SELECT \"Id\" FROM \"Users\" WHERE \"Role\" = 'Instructor' ORDER BY \"CreatedAt\" LIMIT 1),")
    a.append("    (SELECT \"Id\" FROM \"Users\" WHERE \"Role\" = 'Admin' ORDER BY \"CreatedAt\" LIMIT 1)")
    a.append(") AS id;")
    a.append("")
    a.append("DO $$ BEGIN")
    a.append("    IF (SELECT id FROM seed_author) IS NULL THEN")
    a.append("        RAISE EXCEPTION 'Aucun utilisateur Instructor ou Admin : creez-en un d''abord.';")
    a.append("    END IF;")
    a.append("END $$;")
    a.append("")

    for cle, titre, categorie, niveau, duree, description, modules, questions in base.COURSES:
        cid = base.guid("course", cle)
        a.append("-- %s (%d modules, %d questions)" % (titre, len(modules), len(questions)))
        a.append("INSERT INTO \"Courses\" (\"Id\", \"Title\", \"Description\", \"Category\", \"Level\", "
                 "\"DurationMinutes\", \"ThumbnailUrl\", \"InstructorId\", \"CreatedAt\", \"IsPublished\", "
                 "\"IsArchived\", \"Price\", \"Status\")")
        a.append("SELECT '%s', %s, %s, %s, %s, %d, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'"
                 % (cid, lit(titre), lit(description), lit(categorie), lit(niveau), duree))
        a.append("WHERE NOT EXISTS (SELECT 1 FROM \"Courses\" WHERE \"Id\" = '%s');" % cid)

        for ordre, (mtitre, mduree, html) in enumerate(modules, start=1):
            mid = base.guid("module", cle, str(ordre))
            a.append("INSERT INTO \"Modules\" (\"Id\", \"Title\", \"Description\", \"VideoUrl\", \"SubtitlesUrl\", "
                     "\"DurationMinutes\", \"Order\", \"CourseId\")")
            a.append("SELECT '%s', %s, %s, '', '', %d, %d, '%s'"
                     % (mid, lit(mtitre), lit(html.strip()), mduree, ordre, cid))
            a.append("WHERE EXISTS (SELECT 1 FROM \"Courses\" WHERE \"Id\" = '%s')" % cid)
            a.append("  AND NOT EXISTS (SELECT 1 FROM \"Modules\" WHERE \"Id\" = '%s');" % mid)

        for index, (qtexte, options, bonne) in enumerate(questions, start=1):
            qid = base.guid("question", cle, str(index))
            a.append("INSERT INTO \"Questions\" (\"Id\", \"Text\", \"Options\", \"CorrectAnswer\", \"Points\", \"CourseId\")")
            a.append("SELECT '%s', %s, %s, %s, 1, '%s'"
                     % (qid, lit(qtexte), lit(",".join(options)), lit(bonne), cid))
            a.append("WHERE EXISTS (SELECT 1 FROM \"Courses\" WHERE \"Id\" = '%s')" % cid)
            a.append("  AND NOT EXISTS (SELECT 1 FROM \"Questions\" WHERE \"Id\" = '%s');" % qid)
        a.append("")

    a.append("COMMIT;")
    return "\n".join(a) + "\n"


if __name__ == "__main__":
    erreurs = base.verifier()
    if erreurs:
        print("VERIFICATION ECHOUEE :")
        for e in erreurs:
            print("  -", e)
        sys.exit(1)
    cible = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                          "..", "..", "postgres", "seed-courses.pg.sql"))
    os.makedirs(os.path.dirname(cible), exist_ok=True)
    io.open(cible, "w", encoding="utf-8", newline="\n").write(generer())
    print("ecrit : %s (%d octets)" % (cible, os.path.getsize(cible)))
