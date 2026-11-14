# -*- coding: utf-8 -*-
"""Genere scripts/sqlserver/seed-courses.sql a partir du contenu des parties 1 a 3.

Verifie avant generation les invariants imposes par le schema et par le code :
  - Questions.Options est une chaine jointe par des virgules  -> aucune virgule dans une option
  - CorrectAnswer doit correspondre exactement a une option
  - Le HTML insere en SQL ne passe pas par LessonHtml.Sanitize -> balises autorisees seulement
  - Les colonnes NOT NULL doivent recevoir une valeur
"""
import io
import os
import re
import sys
import uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from langues import LANGUES
from web import WEB
from compiles import COMPILES

COURSES = LANGUES + WEB + COMPILES

# Liste reprise de EduPlatform.Core/Services/LessonHtml.cs
TAGS_AUTORISES = {
    "p", "br", "hr", "strong", "b", "em", "i", "u", "s", "mark", "small",
    "h1", "h2", "h3", "h4", "h5", "h6",
    "ul", "ol", "li", "dl", "dt", "dd",
    "blockquote", "pre", "code", "kbd", "samp",
    "a", "img", "figure", "figcaption",
    "table", "thead", "tbody", "tfoot", "tr", "th", "td", "caption", "colgroup", "col",
    "span", "div", "sub", "sup",
}

NAMESPACE = uuid.UUID("6f1b7a40-0c2e-4a1b-9d5e-7c3a11e2b800")


def guid(*parts):
    """GUID deterministe : rejouer le script ne cree jamais de doublon."""
    return str(uuid.uuid5(NAMESPACE, "eduplatform/" + "/".join(parts))).upper()


def sql(texte):
    """Litteral SQL : l'apostrophe se double."""
    return "N'" + texte.replace("'", "''") + "'"


def verifier():
    erreurs = []
    vus = set()

    for cle, titre, categorie, niveau, duree, description, modules, questions in COURSES:
        if cle in vus:
            erreurs.append("cle dupliquee : %s" % cle)
        vus.add(cle)

        if not modules:
            erreurs.append("%s : aucun module" % titre)
        if not questions:
            erreurs.append("%s : aucune question" % titre)

        total = sum(m[1] for m in modules)
        if total != duree:
            erreurs.append(
                "%s : duree annoncee %d min mais somme des modules %d min"
                % (titre, duree, total))

        for mtitre, mduree, html in modules:
            if mduree <= 0:
                erreurs.append("%s / %s : duree invalide" % (titre, mtitre))
            for tag in set(re.findall(r"<\s*/?\s*([a-zA-Z][a-zA-Z0-9]*)", html)):
                if tag.lower() not in TAGS_AUTORISES:
                    erreurs.append(
                        "%s / %s : balise <%s> refusee par LessonHtml"
                        % (titre, mtitre, tag))

        for qtexte, options, bonne in questions:
            if len(options) < 2:
                erreurs.append("%s : question avec moins de 2 options" % titre)
            for opt in options:
                if "," in opt:
                    erreurs.append(
                        "%s : virgule interdite dans l'option \"%s\" "
                        "(Options est joint par des virgules)" % (titre, opt))
            if bonne not in options:
                erreurs.append(
                    "%s : la bonne reponse \"%s\" n'est pas dans les options"
                    % (titre, bonne))
            if len(set(options)) != len(options):
                erreurs.append("%s : options dupliquees" % titre)

    return erreurs


def generer():
    lignes = []
    a = lignes.append

    a("-- ============================================================")
    a("-- EduPlatform - Catalogue de cours : langues et programmation")
    a("-- ============================================================")
    a("-- Genere automatiquement. Ne pas editer a la main :")
    a("-- modifier le generateur puis regenerer ce fichier.")
    a("--")
    a("-- Contenu : %d cours, %d modules, %d questions."
      % (len(COURSES),
         sum(len(c[6]) for c in COURSES),
         sum(len(c[7]) for c in COURSES)))
    a("--")
    a("-- Idempotent : les identifiants sont deterministes et chaque cours")
    a("-- est insere seulement s'il n'existe pas deja.")
    a("--")
    a("-- Encodage : UTF-8 avec BOM. Executer avec :")
    a("--   sqlcmd -S <serveur> -U sa -P <mdp> -C -d EduPlatformDB -i seed-courses.sql")
    a("--")
    a("-- IMPORTANT : l'API met le catalogue en cache Redis pendant 10 minutes.")
    a("-- Une insertion directe en SQL ne declenche pas l'invalidation faite par")
    a("-- les controleurs. Videz le cache apres execution, sinon les cours")
    a("-- n'apparaissent qu'au bout de 10 minutes :")
    a("--   docker exec redis_edu redis-cli DEL courses:all:v2 courses:categories courses:stats")
    a("-- ============================================================")
    a("")
    a("SET NOCOUNT ON;")
    a("GO")
    a("")
    a("USE EduPlatformDB;")
    a("GO")
    a("")
    a("-- L'auteur des cours : le compte instructeur de demonstration,")
    a("-- sinon n'importe quel instructeur, sinon un administrateur.")
    a("DECLARE @InstructorId UNIQUEIDENTIFIER;")
    a("")
    a("SELECT TOP 1 @InstructorId = Id FROM Users WHERE Email = N'instructor@eduplatform.com';")
    a("IF @InstructorId IS NULL")
    a("    SELECT TOP 1 @InstructorId = Id FROM Users WHERE Role = N'Instructor' ORDER BY CreatedAt;")
    a("IF @InstructorId IS NULL")
    a("    SELECT TOP 1 @InstructorId = Id FROM Users WHERE Role = N'Admin' ORDER BY CreatedAt;")
    a("")
    a("IF @InstructorId IS NULL")
    a("BEGIN")
    a("    RAISERROR(N'Aucun utilisateur Instructor ou Admin : executez d''abord seed-data.sql.', 16, 1);")
    a("    RETURN;")
    a("END")
    a("")

    for cle, titre, categorie, niveau, duree, description, modules, questions in COURSES:
        cid = guid("course", cle)

        a("-- ------------------------------------------------------------")
        a("-- %s  (%d modules, %d questions)" % (titre, len(modules), len(questions)))
        a("-- ------------------------------------------------------------")
        a("IF NOT EXISTS (SELECT 1 FROM Courses WHERE Id = '%s')" % cid)
        a("BEGIN")
        a("    INSERT INTO Courses")
        a("        (Id, Title, Description, Category, Level, DurationMinutes,")
        a("         ThumbnailUrl, InstructorId, CreatedAt, IsPublished, IsArchived, Price, Status)")
        a("    VALUES")
        a("        ('%s'," % cid)
        a("         %s," % sql(titre))
        a("         %s," % sql(description))
        a("         %s," % sql(categorie))
        a("         %s," % sql(niveau))
        a("         %d," % duree)
        a("         N''," )
        a("         @InstructorId,")
        a("         GETUTCDATE(),")
        a("         1,          -- IsPublished : visible au catalogue")
        a("         0,          -- IsArchived")
        a("         0,          -- Price : cours gratuit")
        a("         N'Approved' -- Status : requis pour l'affichage public")
        a("        );")
        a("")

        a("    INSERT INTO Modules (Id, Title, Description, VideoUrl, SubtitlesUrl, DurationMinutes, [Order], CourseId)")
        a("    VALUES")
        corps = []
        for ordre, (mtitre, mduree, html) in enumerate(modules, start=1):
            contenu = html.strip()
            corps.append(
                "        ('%s',\n         %s,\n         %s,\n         N'', N'', %d, %d, '%s')"
                % (guid("module", cle, str(ordre)), sql(mtitre), sql(contenu),
                   mduree, ordre, cid))
        a(",\n".join(corps) + ";")
        a("")

        a("    INSERT INTO Questions (Id, Text, Options, CorrectAnswer, Points, CourseId)")
        a("    VALUES")
        corps = []
        for index, (qtexte, options, bonne) in enumerate(questions, start=1):
            corps.append(
                "        ('%s',\n         %s,\n         %s,\n         %s, 1, '%s')"
                % (guid("question", cle, str(index)), sql(qtexte),
                   sql(",".join(options)), sql(bonne), cid))
        a(",\n".join(corps) + ";")
        a("")
        a("    PRINT N'Cours cree : %s';" % titre.replace("'", "''"))
        a("END")
        a("ELSE")
        a("    PRINT N'Deja present : %s';" % titre.replace("'", "''"))
        a("")

    a("GO")
    a("")
    a("PRINT N'';")
    a("PRINT N'Seed du catalogue termine.';")
    a("GO")

    return "\n".join(lignes) + "\n"


if __name__ == "__main__":
    erreurs = verifier()
    if erreurs:
        print("VERIFICATION ECHOUEE :")
        for e in erreurs:
            print("  -", e)
        sys.exit(1)

    cible = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "seed-courses.sql"))
    contenu = generer()
    # BOM UTF-8 : sqlcmd detecte alors l'encodage et les accents passent.
    io.open(cible, "w", encoding="utf-8-sig", newline="\r\n").write(contenu)

    print("Verification OK")
    print("  cours     : %d" % len(COURSES))
    print("  modules   : %d" % sum(len(c[6]) for c in COURSES))
    print("  questions : %d" % sum(len(c[7]) for c in COURSES))
    print("  ecrit     : %s (%d octets)" % (cible, os.path.getsize(cible)))
