-- EduPlatform - Catalogue de cours (PostgreSQL).
-- Genere par scripts/sqlserver/course-catalog/generate_seed_pg.py : ne pas editer.
-- 13 cours, 52 modules, 52 questions. Idempotent.
-- Apres execution, videz le cache :
--   docker exec redis_edu redis-cli DEL courses:all:v2 courses:categories courses:stats

BEGIN;

CREATE TEMP TABLE seed_author AS
SELECT COALESCE(
    (SELECT "Id" FROM "Users" WHERE "Email" = 'instructor@eduplatform.com'),
    (SELECT "Id" FROM "Users" WHERE "Role" = 'Instructor' ORDER BY "CreatedAt" LIMIT 1),
    (SELECT "Id" FROM "Users" WHERE "Role" = 'Admin' ORDER BY "CreatedAt" LIMIT 1)
) AS id;

DO $$ BEGIN
    IF (SELECT id FROM seed_author) IS NULL THEN
        RAISE EXCEPTION 'Aucun utilisateur Instructor ou Admin : creez-en un d''abord.';
    END IF;
END $$;

-- Français — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '2B502998-6BB3-514F-85C6-DB4A1EC46E32', 'Français — les bases', 'Premiers pas en français : alphabet et prononciation, salutations, présentation de soi, articles et genre des noms, puis les verbes être et avoir au présent. Cours pensé pour un grand débutant, sans prérequis.', 'Langues', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '34D86735-6012-50B5-AD32-D8AB8590B79A', 'Alphabet et prononciation', '<h3>L''alphabet français</h3>
<p>Le français utilise les 26 lettres de l''alphabet latin, auxquelles s''ajoutent des signes appelés <strong>accents</strong>.</p>
<ul>
  <li><strong>é</strong> (accent aigu) : <em>café</em>, <em>été</em></li>
  <li><strong>è ê</strong> (accent grave et circonflexe) : <em>père</em>, <em>fenêtre</em></li>
  <li><strong>ç</strong> (cédille) : <em>français</em> — le c se prononce alors comme un s</li>
</ul>
<h4>Ce qui surprend souvent</h4>
<p>Beaucoup de lettres finales ne se prononcent pas. On écrit <em>petit</em> mais on entend « peti ». On écrit <em>vous parlez</em> mais on entend « vou parlé ».</p>
<p>Deux sons à repérer tout de suite :</p>
<ul>
  <li><strong>ou</strong> se prononce comme dans <em>bonjour</em></li>
  <li><strong>u</strong> est un son différent : <em>tu</em>, <em>rue</em>. Arrondissez les lèvres comme pour « ou » mais placez la langue comme pour « i ».</li>
</ul>
<p>Entraînez-vous à voix haute : <em>bonjour</em> / <em>bonne nuit</em> / <em>merci</em> / <em>s''il vous plaît</em>.</p>', '', '', 60, 1, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '34D86735-6012-50B5-AD32-D8AB8590B79A');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '390446CE-D5B2-5671-B800-1E20D6FB7F72', 'Saluer et se présenter', '<h3>Les salutations</h3>
<ul>
  <li><strong>Bonjour</strong> — du matin jusqu''en fin d''après-midi</li>
  <li><strong>Bonsoir</strong> — à partir du soir</li>
  <li><strong>Salut</strong> — familier, entre amis uniquement</li>
  <li><strong>Au revoir</strong> — pour partir</li>
</ul>
<h4>Se présenter</h4>
<p>Trois phrases suffisent pour une première rencontre :</p>
<ul>
  <li>Je m''appelle Marie.</li>
  <li>J''habite à Paris.</li>
  <li>Je suis étudiante.</li>
</ul>
<h4>Tu ou vous ?</h4>
<p>C''est une distinction importante en français. On dit <strong>tu</strong> à un ami ou à un enfant ; on dit <strong>vous</strong> à un inconnu, à une personne plus âgée ou dans un cadre professionnel. <em>Vous</em> sert aussi de pluriel dans tous les cas.</p>
<p>En cas de doute, utilisez <strong>vous</strong> : c''est toujours poli.</p>', '', '', 60, 2, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '390446CE-D5B2-5671-B800-1E20D6FB7F72');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'F6369DCC-5D34-5729-8862-8C7853B49AFE', 'Les articles et le genre', '<h3>Chaque nom a un genre</h3>
<p>En français, un nom est soit <strong>masculin</strong>, soit <strong>féminin</strong>. Ce genre n''est pas logique : il s''apprend avec le mot.</p>
<h4>Les articles définis</h4>
<ul>
  <li><strong>le</strong> + nom masculin : <em>le livre</em></li>
  <li><strong>la</strong> + nom féminin : <em>la table</em></li>
  <li><strong>l''</strong> devant une voyelle : <em>l''ami</em> / <em>l''école</em></li>
  <li><strong>les</strong> au pluriel : <em>les livres</em> / <em>les tables</em></li>
</ul>
<h4>Les articles indéfinis</h4>
<ul>
  <li><strong>un</strong> livre (masculin)</li>
  <li><strong>une</strong> table (féminin)</li>
  <li><strong>des</strong> livres (pluriel)</li>
</ul>
<p><strong>Conseil pratique</strong> : n''apprenez jamais un nom seul. Apprenez toujours <em>une table</em> et non <em>table</em> : l''article vous rappelle le genre.</p>', '', '', 60, 3, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'F6369DCC-5D34-5729-8862-8C7853B49AFE');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '0FDC7D27-1A45-5674-A4B2-8A6405681E62', 'Être et avoir au présent', '<h3>Les deux verbes indispensables</h3>
<p>Ces deux verbes sont irréguliers et servent partout. Apprenez-les par cœur.</p>
<h4>Le verbe être</h4>
<ul>
  <li>je <strong>suis</strong></li>
  <li>tu <strong>es</strong></li>
  <li>il / elle <strong>est</strong></li>
  <li>nous <strong>sommes</strong></li>
  <li>vous <strong>êtes</strong></li>
  <li>ils / elles <strong>sont</strong></li>
</ul>
<h4>Le verbe avoir</h4>
<ul>
  <li>j''<strong>ai</strong></li>
  <li>tu <strong>as</strong></li>
  <li>il / elle <strong>a</strong></li>
  <li>nous <strong>avons</strong></li>
  <li>vous <strong>avez</strong></li>
  <li>ils / elles <strong>ont</strong></li>
</ul>
<h4>Attention à l''âge</h4>
<p>En français on <strong>a</strong> un âge, on ne l''<em>est</em> pas. On dit <em>j''ai vingt ans</em>. Dire « je suis vingt ans » est une erreur fréquente chez les anglophones.</p>', '', '', 60, 4, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '0FDC7D27-1A45-5674-A4B2-8A6405681E62');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '2DDE0BB1-0AE9-5B6C-9EC2-A2C4EDA5F8DF', 'Comment se prononce le « ç » dans le mot français ?', 'Comme un s,Comme un k,Comme un ch,Il est muet', 'Comme un s', 1, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '2DDE0BB1-0AE9-5B6C-9EC2-A2C4EDA5F8DF');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '214490AB-CC8C-5226-A8B9-1F3BC730AA64', 'Quel article accompagne le nom féminin table ?', 'la,le,un,les', 'la', 1, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '214490AB-CC8C-5226-A8B9-1F3BC730AA64');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '2381C680-A997-58DF-A228-51D95C0C16CF', 'Quelle est la forme correcte du verbe être à la deuxième personne du pluriel ?', 'vous êtes,vous sommes,vous est,vous ont', 'vous êtes', 1, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '2381C680-A997-58DF-A228-51D95C0C16CF');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '00F093B5-4F12-5ADD-AA5B-F84B9A1E266D', 'Comment dit-on son âge en français ?', 'J''ai vingt ans,Je suis vingt ans,J''ai vingt années,Je fais vingt ans', 'J''ai vingt ans', 1, '2B502998-6BB3-514F-85C6-DB4A1EC46E32'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '2B502998-6BB3-514F-85C6-DB4A1EC46E32')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '00F093B5-4F12-5ADD-AA5B-F84B9A1E266D');

-- Anglais — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '59720B58-9A97-517B-BBCE-7CA9F30F6D4D', 'Anglais — les bases', 'Démarrer en anglais : salutations et présentation, le verbe to be, les pronoms, le présent simple et les questions courantes. Les explications sont en français, les exemples en anglais.', 'Langues', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'A27983BA-C9BC-5599-B3BF-C69944F865C9', 'Greetings and introductions', '<h3>Saluer en anglais</h3>
<ul>
  <li><strong>Hello</strong> / <strong>Hi</strong> — bonjour (hi est plus familier)</li>
  <li><strong>Good morning</strong> — jusqu''à midi</li>
  <li><strong>Good afternoon</strong> — de midi au soir</li>
  <li><strong>Good evening</strong> — le soir</li>
  <li><strong>Goodbye</strong> / <strong>Bye</strong> — au revoir</li>
</ul>
<h4>Se présenter</h4>
<ul>
  <li><em>My name is Marie.</em> — Je m''appelle Marie.</li>
  <li><em>I''m from France.</em> — Je viens de France.</li>
  <li><em>Nice to meet you.</em> — Enchanté.</li>
</ul>
<h4>Une bonne nouvelle</h4>
<p>L''anglais ne distingue pas <em>tu</em> et <em>vous</em> : <strong>you</strong> sert dans tous les cas, au singulier comme au pluriel, au formel comme au familier. C''est une difficulté du français que vous n''aurez pas ici.</p>', '', '', 60, 1, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'A27983BA-C9BC-5599-B3BF-C69944F865C9');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'D93AA5B1-7915-5FAB-AC2C-BFFC8F36AFC8', 'The verb to be', '<h3>Le verbe to be (être)</h3>
<ul>
  <li>I <strong>am</strong> — je suis</li>
  <li>you <strong>are</strong> — tu es / vous êtes</li>
  <li>he / she / it <strong>is</strong> — il / elle est</li>
  <li>we <strong>are</strong> — nous sommes</li>
  <li>they <strong>are</strong> — ils / elles sont</li>
</ul>
<h4>Les formes contractées</h4>
<p>À l''oral et dans un écrit informel on contracte presque toujours :</p>
<ul>
  <li>I am → <strong>I''m</strong></li>
  <li>you are → <strong>you''re</strong></li>
  <li>he is → <strong>he''s</strong></li>
  <li>they are → <strong>they''re</strong></li>
</ul>
<h4>L''âge se dit avec to be</h4>
<p>Contrairement au français qui utilise <em>avoir</em>, l''anglais utilise <strong>to be</strong> : <em>I am twenty years old</em>. Dire « I have twenty years » est une erreur typique des francophones.</p>', '', '', 60, 2, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'D93AA5B1-7915-5FAB-AC2C-BFFC8F36AFC8');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '3D273F8D-945D-568B-A2DB-88FE9A713B8E', 'The present simple', '<h3>Parler de ses habitudes</h3>
<p>Le présent simple décrit ce qui est vrai en général ou ce qu''on fait régulièrement.</p>
<ul>
  <li>I <strong>work</strong> in Paris.</li>
  <li>You <strong>speak</strong> French.</li>
  <li>She <strong>work<em>s</em></strong> in Paris.</li>
</ul>
<h4>La règle du s</h4>
<p>À la troisième personne du singulier (<em>he</em>, <em>she</em>, <em>it</em>), le verbe prend un <strong>s</strong>. C''est l''erreur la plus fréquente des débutants.</p>
<h4>La forme négative</h4>
<ul>
  <li>I <strong>do not</strong> work — I <strong>don''t</strong> work</li>
  <li>She <strong>does not</strong> work — She <strong>doesn''t</strong> work</li>
</ul>
<p>Remarquez : quand on utilise <em>doesn''t</em>, le verbe principal perd son s. On dit <em>she doesn''t work</em> et jamais « she doesn''t works ».</p>', '', '', 60, 3, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '3D273F8D-945D-568B-A2DB-88FE9A713B8E');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'A4F64815-6726-57F2-8C26-D9A91AECB7CE', 'Asking questions', '<h3>Poser une question</h3>
<p>Avec <strong>to be</strong>, on inverse simplement :</p>
<ul>
  <li><em>Are you French?</em></li>
  <li><em>Is she a teacher?</em></li>
</ul>
<p>Avec les autres verbes, on ajoute <strong>do</strong> ou <strong>does</strong> au début :</p>
<ul>
  <li><em>Do you speak English?</em></li>
  <li><em>Does he live in London?</em></li>
</ul>
<h4>Les mots interrogatifs</h4>
<ul>
  <li><strong>What</strong> — quoi : <em>What is your name?</em></li>
  <li><strong>Where</strong> — où : <em>Where do you live?</em></li>
  <li><strong>When</strong> — quand : <em>When do you start?</em></li>
  <li><strong>Who</strong> — qui : <em>Who is she?</em></li>
  <li><strong>Why</strong> — pourquoi : <em>Why do you study English?</em></li>
  <li><strong>How</strong> — comment : <em>How are you?</em></li>
</ul>', '', '', 60, 4, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'A4F64815-6726-57F2-8C26-D9A91AECB7CE');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '28CE87D3-9409-5EB8-B88E-30017E1D0AB5', 'Comment traduit-on « j''ai vingt ans » en anglais ?', 'I am twenty years old,I have twenty years,I have twenty years old,I am twenty years', 'I am twenty years old', 1, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '28CE87D3-9409-5EB8-B88E-30017E1D0AB5');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'ACDEEA72-CCD6-5E6A-A32E-C6C3BBEBAE6A', 'Quelle est la forme correcte au présent simple ?', 'She works in Paris,She work in Paris,She working in Paris,She is work in Paris', 'She works in Paris', 1, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'ACDEEA72-CCD6-5E6A-A32E-C6C3BBEBAE6A');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'BF0693C2-A3E0-545C-B97A-2370F67B751E', 'Quel auxiliaire utilise-t-on pour poser une question avec he ?', 'does,do,is,are', 'does', 1, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'BF0693C2-A3E0-545C-B97A-2370F67B751E');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'F1D2311F-E69B-546D-9097-CD8DE1B2A828', 'Que signifie le mot interrogatif where ?', 'où,quand,pourquoi,comment', 'où', 1, '59720B58-9A97-517B-BBCE-7CA9F30F6D4D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '59720B58-9A97-517B-BBCE-7CA9F30F6D4D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'F1D2311F-E69B-546D-9097-CD8DE1B2A828');

-- Allemand — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '1FD19561-DCF9-529E-867F-B69A77169DC7', 'Allemand — les bases', 'Débuter en allemand : prononciation et lettres particulières, salutations, les trois genres et leurs articles, le verbe sein et l''ordre des mots dans la phrase. Explications en français.', 'Langues', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'F1B1220F-34E1-57F7-9F7F-07A4BA5454F7', 'Aussprache — la prononciation', '<h3>Des lettres propres à l''allemand</h3>
<ul>
  <li><strong>ä</strong> — proche du è français : <em>Mädchen</em> (jeune fille)</li>
  <li><strong>ö</strong> — proche du eu de <em>peur</em> : <em>schön</em> (beau)</li>
  <li><strong>ü</strong> — comme le u français : <em>über</em> (au-dessus)</li>
  <li><strong>ß</strong> — se prononce comme un s dur : <em>Straße</em> (rue)</li>
</ul>
<h4>Quelques combinaisons</h4>
<ul>
  <li><strong>sch</strong> se prononce « ch » comme dans chat : <em>Schule</em> (école)</li>
  <li><strong>ei</strong> se prononce « aï » : <em>mein</em> (mon)</li>
  <li><strong>ie</strong> se prononce « i » long : <em>Liebe</em> (amour)</li>
  <li><strong>z</strong> se prononce « ts » : <em>Zeit</em> (temps)</li>
</ul>
<h4>Une règle qui aide beaucoup</h4>
<p>L''allemand se prononce comme il s''écrit, bien plus régulièrement que le français ou l''anglais. Une fois les sons appris, vous pourrez lire presque n''importe quel mot à voix haute.</p>
<p>Autre règle à retenir dès maintenant : <strong>tous les noms communs prennent une majuscule</strong>, où qu''ils soient dans la phrase.</p>', '', '', 60, 1, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'F1B1220F-34E1-57F7-9F7F-07A4BA5454F7');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '0445A91D-5D01-567C-BFEF-BC1E1DCBD4C6', 'Begrüßung — saluer et se présenter', '<h3>Les salutations</h3>
<ul>
  <li><strong>Guten Morgen</strong> — bonjour (le matin)</li>
  <li><strong>Guten Tag</strong> — bonjour (la journée)</li>
  <li><strong>Guten Abend</strong> — bonsoir</li>
  <li><strong>Hallo</strong> — salut (familier)</li>
  <li><strong>Auf Wiedersehen</strong> — au revoir ; <strong>Tschüss</strong> en familier</li>
</ul>
<h4>Se présenter</h4>
<ul>
  <li><em>Ich heiße Marie.</em> — Je m''appelle Marie.</li>
  <li><em>Ich komme aus Frankreich.</em> — Je viens de France.</li>
  <li><em>Ich wohne in Berlin.</em> — J''habite à Berlin.</li>
</ul>
<h4>Du ou Sie ?</h4>
<p>Comme le français, l''allemand distingue le familier et le poli. <strong>du</strong> pour un proche, <strong>Sie</strong> pour un inconnu ou un supérieur. Notez que <em>Sie</em> poli s''écrit toujours avec une majuscule.</p>', '', '', 60, 2, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '0445A91D-5D01-567C-BFEF-BC1E1DCBD4C6');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '5BBBF266-0ECC-5FE2-878D-34051E211034', 'Die Artikel — trois genres', '<h3>Trois genres au lieu de deux</h3>
<p>L''allemand ajoute un genre neutre à côté du masculin et du féminin.</p>
<ul>
  <li><strong>der</strong> — masculin : <em>der Tisch</em> (la table)</li>
  <li><strong>die</strong> — féminin : <em>die Lampe</em> (la lampe)</li>
  <li><strong>das</strong> — neutre : <em>das Buch</em> (le livre)</li>
</ul>
<p>Au pluriel, les trois genres utilisent <strong>die</strong> : <em>die Bücher</em> (les livres).</p>
<h4>Les articles indéfinis</h4>
<ul>
  <li><strong>ein</strong> Tisch (masculin)</li>
  <li><strong>eine</strong> Lampe (féminin)</li>
  <li><strong>ein</strong> Buch (neutre)</li>
</ul>
<h4>Comment faire ?</h4>
<p>Le genre allemand ne correspond pas au genre français : <em>la table</em> est féminine en français mais <em>der Tisch</em> est masculin en allemand. Apprenez donc toujours le nom avec son article.</p>', '', '', 60, 3, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '5BBBF266-0ECC-5FE2-878D-34051E211034');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'E12A298D-1F12-531E-9C87-5AC6584ACC7C', 'Sein und Wortstellung', '<h3>Le verbe sein (être)</h3>
<ul>
  <li>ich <strong>bin</strong></li>
  <li>du <strong>bist</strong></li>
  <li>er / sie / es <strong>ist</strong></li>
  <li>wir <strong>sind</strong></li>
  <li>ihr <strong>seid</strong></li>
  <li>sie / Sie <strong>sind</strong></li>
</ul>
<h3>La place du verbe</h3>
<p>C''est la règle la plus importante de la phrase allemande : dans une affirmation, <strong>le verbe conjugué occupe toujours la deuxième position</strong>.</p>
<ul>
  <li><em>Ich <strong>lerne</strong> heute Deutsch.</em></li>
  <li><em>Heute <strong>lerne</strong> ich Deutsch.</em></li>
</ul>
<p>Dans la seconde phrase, <em>heute</em> (aujourd''hui) passe en tête, et le sujet <em>ich</em> passe après le verbe. Le verbe, lui, ne bouge pas de la deuxième place.</p>', '', '', 60, 4, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'E12A298D-1F12-531E-9C87-5AC6584ACC7C');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '5A4C4B1E-1630-5F0F-87F0-1B202C7177C1', 'Quel article accompagne le nom neutre Buch ?', 'das,der,die,ein', 'das', 1, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '5A4C4B1E-1630-5F0F-87F0-1B202C7177C1');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '1A3CCAE9-22B9-5908-980E-F4C8EFAF2453', 'Comment se prononce la lettre ß ?', 'Comme un s dur,Comme un b,Comme un z français,Elle est muette', 'Comme un s dur', 1, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '1A3CCAE9-22B9-5908-980E-F4C8EFAF2453');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '25DBDE08-4D27-5FC9-9E4B-EB7ECBEE081C', 'Quelle est la forme du verbe sein avec du ?', 'bist,bin,ist,sind', 'bist', 1, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '25DBDE08-4D27-5FC9-9E4B-EB7ECBEE081C');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'EB122F98-8985-5309-9FF4-A8AA59B05B30', 'Dans une phrase affirmative allemande, où se place le verbe conjugué ?', 'En deuxième position,Toujours en premier,Toujours à la fin,Juste après le sujet', 'En deuxième position', 1, '1FD19561-DCF9-529E-867F-B69A77169DC7'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '1FD19561-DCF9-529E-867F-B69A77169DC7')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'EB122F98-8985-5309-9FF4-A8AA59B05B30');

-- HTML — structurer une page web (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '58727428-6B1C-5683-892D-197A06868DB1', 'HTML — structurer une page web', 'Le langage de structure du web : balises et attributs, squelette d''un document, texte et liens, images, listes et tableaux, puis les formulaires. Aucun prérequis, c''est le point de départ de tout développement web.', 'Programmation', 'Debutant', 180, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'D76E58C8-4DA3-517C-9BE8-36CFB8E94A8B', 'Balises et structure d''un document', '<h3>Qu''est-ce que le HTML ?</h3>
<p>HTML signifie <em>HyperText Markup Language</em>. Ce n''est pas un langage de programmation : il ne calcule rien et ne prend aucune décision. Il <strong>décrit la structure</strong> d''un document : ceci est un titre, ceci est un paragraphe, ceci est une liste.</p>
<h4>Une balise</h4>
<p>Une balise s''ouvre et se ferme. Le contenu se place entre les deux :</p>
<pre><code>&lt;p&gt;Ceci est un paragraphe.&lt;/p&gt;</code></pre>
<p>Certaines balises n''ont pas de contenu et ne se ferment pas, comme <code>&lt;br&gt;</code> (saut de ligne) ou <code>&lt;img&gt;</code>.</p>
<h4>Le squelette minimal</h4>
<pre><code>&lt;!DOCTYPE html&gt;
&lt;html lang="fr"&gt;
  &lt;head&gt;
    &lt;meta charset="utf-8"&gt;
    &lt;title&gt;Ma page&lt;/title&gt;
  &lt;/head&gt;
  &lt;body&gt;
    &lt;h1&gt;Bonjour&lt;/h1&gt;
  &lt;/body&gt;
&lt;/html&gt;</code></pre>
<p>Le <strong>head</strong> contient les informations sur la page et n''est pas affiché. Le <strong>body</strong> contient tout ce que l''utilisateur voit.</p>', '', '', 45, 1, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'D76E58C8-4DA3-517C-9BE8-36CFB8E94A8B');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '34A1A065-4777-550E-BF91-EBB068C1083A', 'Texte, liens et images', '<h3>Les titres</h3>
<p>Six niveaux existent de <code>&lt;h1&gt;</code> à <code>&lt;h6&gt;</code>. Ils forment un plan : on n''utilise qu''un seul <code>&lt;h1&gt;</code> par page et on ne saute pas de niveau.</p>
<h3>Mettre en valeur</h3>
<ul>
  <li><code>&lt;strong&gt;</code> — importance forte</li>
  <li><code>&lt;em&gt;</code> — emphase</li>
</ul>
<p>Évitez les anciennes balises <code>&lt;b&gt;</code> et <code>&lt;i&gt;</code> : elles décrivent une apparence et non un sens.</p>
<h3>Les liens</h3>
<pre><code>&lt;a href="https://exemple.fr"&gt;Visiter le site&lt;/a&gt;</code></pre>
<p>L''attribut <strong>href</strong> indique la destination. Le texte du lien doit décrire la cible : écrivez « Consulter le tarif » plutôt que « cliquez ici ».</p>
<h3>Les images</h3>
<pre><code>&lt;img src="chat.jpg" alt="Un chat roux endormi"&gt;</code></pre>
<p>L''attribut <strong>alt</strong> est obligatoire : il décrit l''image pour les lecteurs d''écran et s''affiche si l''image ne charge pas.</p>', '', '', 45, 2, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '34A1A065-4777-550E-BF91-EBB068C1083A');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '15032F74-7D0E-5756-9E57-65920FE44222', 'Listes et tableaux', '<h3>Les listes</h3>
<p>Liste non ordonnée, quand l''ordre n''a pas d''importance :</p>
<pre><code>&lt;ul&gt;
  &lt;li&gt;Pain&lt;/li&gt;
  &lt;li&gt;Lait&lt;/li&gt;
&lt;/ul&gt;</code></pre>
<p>Liste ordonnée, quand l''ordre compte :</p>
<pre><code>&lt;ol&gt;
  &lt;li&gt;Préchauffer le four&lt;/li&gt;
  &lt;li&gt;Enfourner&lt;/li&gt;
&lt;/ol&gt;</code></pre>
<h3>Les tableaux</h3>
<p>Un tableau sert à présenter des <strong>données</strong>, jamais à construire une mise en page.</p>
<pre><code>&lt;table&gt;
  &lt;thead&gt;
    &lt;tr&gt;&lt;th&gt;Ville&lt;/th&gt;&lt;th&gt;Habitants&lt;/th&gt;&lt;/tr&gt;
  &lt;/thead&gt;
  &lt;tbody&gt;
    &lt;tr&gt;&lt;td&gt;Lyon&lt;/td&gt;&lt;td&gt;520000&lt;/td&gt;&lt;/tr&gt;
  &lt;/tbody&gt;
&lt;/table&gt;</code></pre>
<p><code>&lt;th&gt;</code> désigne une cellule d''en-tête et <code>&lt;td&gt;</code> une cellule de données.</p>', '', '', 45, 3, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '15032F74-7D0E-5756-9E57-65920FE44222');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'D7A78372-F27C-5421-AF8C-ADFF2E8573F2', 'Les formulaires', '<h3>Collecter des informations</h3>
<pre><code>&lt;form action="/inscription" method="post"&gt;
  &lt;label for="email"&gt;Email&lt;/label&gt;
  &lt;input type="email" id="email" name="email" required&gt;
  &lt;button type="submit"&gt;Envoyer&lt;/button&gt;
&lt;/form&gt;</code></pre>
<h4>Le label est indispensable</h4>
<p>L''attribut <strong>for</strong> du label doit reprendre l''<strong>id</strong> du champ. Cela permet au lecteur d''écran d''annoncer le bon libellé, et un clic sur le texte place le curseur dans le champ.</p>
<h4>Quelques types de champ</h4>
<ul>
  <li><code>text</code> — texte libre</li>
  <li><code>email</code> — vérifie le format</li>
  <li><code>password</code> — masque la saisie</li>
  <li><code>number</code> — nombre</li>
  <li><code>checkbox</code> — case à cocher</li>
</ul>
<p><strong>Important</strong> : la validation du navigateur est un confort pour l''utilisateur, pas une sécurité. Les données doivent toujours être revalidées côté serveur.</p>', '', '', 45, 4, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'D7A78372-F27C-5421-AF8C-ADFF2E8573F2');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '8B392F06-3C74-53EA-AB27-530972D5A2A7', 'Quel attribut d''une balise img décrit l''image pour un lecteur d''écran ?', 'alt,src,title,name', 'alt', 1, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '8B392F06-3C74-53EA-AB27-530972D5A2A7');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'C5738789-AE34-5A57-94FF-2BF9E4756B95', 'Quelle balise contient les éléments visibles par l''utilisateur ?', 'body,head,html,title', 'body', 1, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'C5738789-AE34-5A57-94FF-2BF9E4756B95');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '13572FAC-2F57-5B99-A26D-DA0726CE779C', 'Quelle liste utiliser quand l''ordre des éléments compte ?', 'ol,ul,li,dl', 'ol', 1, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '13572FAC-2F57-5B99-A26D-DA0726CE779C');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '7C108E54-E3FA-5FD5-9322-C89F35D55577', 'À quoi doit correspondre l''attribut for d''un label ?', 'À l''id du champ,Au name du champ,Au type du champ,À la valeur du champ', 'À l''id du champ', 1, '58727428-6B1C-5683-892D-197A06868DB1'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '58727428-6B1C-5683-892D-197A06868DB1')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '7C108E54-E3FA-5FD5-9322-C89F35D55577');

-- CSS — mettre en forme une page web (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '89882025-245A-52BD-850F-86FF9754EDB5', 'CSS — mettre en forme une page web', 'Donner une apparence au HTML : sélecteurs et cascade, couleurs et texte, le modèle de boîte, puis la mise en page avec Flexbox et le responsive. Le cours HTML est un prérequis utile.', 'Programmation', 'Debutant', 180, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'DC928FA9-0683-5D71-AD33-24FA4C5371E0', 'Sélecteurs et cascade', '<h3>Lier le CSS au HTML</h3>
<pre><code>&lt;link rel="stylesheet" href="style.css"&gt;</code></pre>
<h3>Une règle CSS</h3>
<pre><code>p {
  color: navy;
  font-size: 16px;
}</code></pre>
<p><code>p</code> est le <strong>sélecteur</strong>, et ce qui est entre accolades forme les <strong>déclarations</strong>.</p>
<h3>Les sélecteurs de base</h3>
<ul>
  <li><code>p</code> — toutes les balises p</li>
  <li><code>.carte</code> — tous les éléments avec <code>class="carte"</code></li>
  <li><code>#menu</code> — l''élément avec <code>id="menu"</code></li>
  <li><code>.carte p</code> — les p situés dans un élément de classe carte</li>
</ul>
<h3>La spécificité</h3>
<p>Quand deux règles s''appliquent au même élément, la plus <strong>spécifique</strong> gagne : un id l''emporte sur une classe, qui l''emporte sur une balise. À spécificité égale, c''est la dernière écrite qui gagne.</p>
<p>Préférez les classes. Les id et le mot-clé <code>!important</code> rendent une feuille de style difficile à maintenir.</p>', '', '', 45, 1, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'DC928FA9-0683-5D71-AD33-24FA4C5371E0');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'DEFD1D74-34E6-594D-8CD8-E3C243F9C055', 'Couleurs et typographie', '<h3>Exprimer une couleur</h3>
<ul>
  <li>par nom : <code>red</code></li>
  <li>en hexadécimal : <code>#6d28d9</code></li>
  <li>en rgb : <code>rgb(109 40 217)</code></li>
</ul>
<h3>Le texte</h3>
<pre><code>body {
  font-family: system-ui, sans-serif;
  font-size: 16px;
  line-height: 1.6;
  color: #1b2232;
}</code></pre>
<p>Une <code>line-height</code> d''environ 1.5 à 1.7 rend un texte long nettement plus lisible.</p>
<h3>Les variables CSS</h3>
<pre><code>:root {
  --couleur-principale: #6d28d9;
}

.bouton {
  background: var(--couleur-principale);
}</code></pre>
<p>Définir ses couleurs une seule fois évite de les répéter partout et permet de changer tout un thème en un endroit.</p>
<h4>Le contraste</h4>
<p>Un texte doit atteindre un rapport de contraste d''au moins <strong>4,5 pour 1</strong> avec son fond. Du gris clair sur blanc est illisible pour beaucoup de personnes.</p>', '', '', 45, 2, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'DEFD1D74-34E6-594D-8CD8-E3C243F9C055');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '8932CBB7-7303-51E7-A4A6-8DF385DB7A9A', 'Le modèle de boîte', '<h3>Quatre couches</h3>
<p>Tout élément HTML est une boîte composée, de l''intérieur vers l''extérieur :</p>
<ul>
  <li><strong>content</strong> — le contenu</li>
  <li><strong>padding</strong> — l''espace intérieur</li>
  <li><strong>border</strong> — la bordure</li>
  <li><strong>margin</strong> — l''espace extérieur</li>
</ul>
<h3>Le piège classique</h3>
<p>Par défaut, <code>width</code> ne décrit que le contenu : une boîte de 200px avec 20px de padding occupe en réalité 240px. D''où cette règle que presque tous les projets écrivent en tête de feuille :</p>
<pre><code>* {
  box-sizing: border-box;
}</code></pre>
<p>La largeur demandée inclut alors le padding et la bordure, ce qui est bien plus prévisible.</p>
<h3>display</h3>
<ul>
  <li><code>block</code> — occupe toute la largeur</li>
  <li><code>inline</code> — reste dans le flux du texte</li>
  <li><code>none</code> — retire l''élément de l''affichage</li>
</ul>', '', '', 45, 3, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '8932CBB7-7303-51E7-A4A6-8DF385DB7A9A');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '2AE76685-E1DC-5639-98B5-12FCFCDFF7F1', 'Flexbox et responsive', '<h3>Flexbox</h3>
<p>Flexbox aligne des éléments sur une ligne ou une colonne.</p>
<pre><code>.barre {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
}</code></pre>
<ul>
  <li><strong>justify-content</strong> — répartition sur l''axe principal</li>
  <li><strong>align-items</strong> — alignement sur l''axe perpendiculaire</li>
  <li><strong>gap</strong> — espace entre les éléments</li>
</ul>
<h3>Les media queries</h3>
<pre><code>@media (max-width: 600px) {
  .grille {
    grid-template-columns: 1fr;
  }
}</code></pre>
<p>La règle s''applique uniquement si la condition est vraie. Ici, sous 600px de large, la grille passe à une seule colonne.</p>
<h4>Mobile first</h4>
<p>Écrivez d''abord le style pour petit écran, puis ajoutez des media queries pour les écrans plus larges. On obtient un CSS plus simple qu''en partant du bureau.</p>', '', '', 45, 4, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '2AE76685-E1DC-5639-98B5-12FCFCDFF7F1');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '0B23CF2D-CF0D-552B-8C6C-B87A528E5112', 'Quel sélecteur cible les éléments ayant class égale à carte ?', '.carte,#carte,carte,*carte', '.carte', 1, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '0B23CF2D-CF0D-552B-8C6C-B87A528E5112');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '05AA08B1-761F-5DCD-BF7F-FF5A8E3B176F', 'Que fait la déclaration box-sizing avec la valeur border-box ?', 'Elle inclut padding et bordure dans la largeur,Elle supprime les marges,Elle ajoute une bordure à tous les éléments,Elle centre l''élément', 'Elle inclut padding et bordure dans la largeur', 1, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '05AA08B1-761F-5DCD-BF7F-FF5A8E3B176F');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '75604DFA-F3D2-528B-9CD2-60EED0935E63', 'Quelle propriété répartit les éléments sur l''axe principal d''un conteneur flex ?', 'justify-content,align-items,flex-direction,gap', 'justify-content', 1, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '75604DFA-F3D2-528B-9CD2-60EED0935E63');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'D77046A6-585D-5EC9-B4D3-0E80E4063582', 'Quel rapport de contraste minimum un texte doit-il atteindre ?', '4.5 pour 1,2 pour 1,10 pour 1,1.5 pour 1', '4.5 pour 1', 1, '89882025-245A-52BD-850F-86FF9754EDB5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '89882025-245A-52BD-850F-86FF9754EDB5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'D77046A6-585D-5EC9-B4D3-0E80E4063582');

-- JavaScript — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D', 'JavaScript — les bases', 'Rendre une page interactive : variables et types, conditions et boucles, fonctions et tableaux, puis manipulation du DOM et gestion des événements. HTML et CSS sont des prérequis utiles.', 'Programmation', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'EDD1553B-BEA3-5F7C-85DC-163102CAAFB3', 'Variables et types', '<h3>Déclarer une variable</h3>
<pre><code>let compteur = 0;
const nom = "Marie";</code></pre>
<ul>
  <li><strong>const</strong> — la valeur ne sera pas réassignée. À utiliser par défaut.</li>
  <li><strong>let</strong> — la valeur changera.</li>
  <li><strong>var</strong> — ancienne syntaxe aux règles de portée déroutantes. À éviter.</li>
</ul>
<h3>Les types</h3>
<ul>
  <li><code>number</code> : <code>42</code> et <code>3.14</code> sont du même type</li>
  <li><code>string</code> : <code>"bonjour"</code></li>
  <li><code>boolean</code> : <code>true</code> ou <code>false</code></li>
  <li><code>null</code> — absence volontaire de valeur</li>
  <li><code>undefined</code> — valeur jamais affectée</li>
</ul>
<h3>Comparer : le piège le plus connu</h3>
<pre><code>1 == "1"    // true  : convertit avant de comparer
1 === "1"   // false : compare aussi le type</code></pre>
<p><strong>Utilisez toujours <code>===</code></strong>. L''opérateur <code>==</code> applique des conversions implicites surprenantes.</p>', '', '', 60, 1, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'EDD1553B-BEA3-5F7C-85DC-163102CAAFB3');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '76CDE568-0FB0-53AA-8B10-BD034D1CF690', 'Conditions et boucles', '<h3>Les conditions</h3>
<pre><code>if (age >= 18) {
  console.log("majeur");
} else {
  console.log("mineur");
}</code></pre>
<h4>Les valeurs falsy</h4>
<p>Six valeurs sont considérées comme fausses dans une condition : <code>false</code>, <code>0</code>, <code>""</code>, <code>null</code>, <code>undefined</code> et <code>NaN</code>. <strong>Tout le reste est vrai</strong>, y compris le tableau vide <code>[]</code> et l''objet vide <code>{}</code>.</p>
<h3>Les boucles</h3>
<pre><code>for (let i = 0; i &lt; 5; i++) {
  console.log(i);
}

const fruits = ["pomme", "poire"];
for (const fruit of fruits) {
  console.log(fruit);
}</code></pre>
<p><code>for...of</code> parcourt les <em>valeurs</em> et rend le code bien plus lisible qu''une boucle à index quand on n''a pas besoin de la position.</p>', '', '', 60, 2, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '76CDE568-0FB0-53AA-8B10-BD034D1CF690');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '59588471-8D53-5557-8EDA-B501910F8BC1', 'Fonctions et tableaux', '<h3>Déclarer une fonction</h3>
<pre><code>function additionner(a, b) {
  return a + b;
}

const multiplier = (a, b) =&gt; a * b;</code></pre>
<p>La seconde forme est une <strong>fonction fléchée</strong>. Sans accolades, la valeur est retournée automatiquement.</p>
<h3>Les tableaux</h3>
<pre><code>const nombres = [4, 8, 15];

nombres.push(16);              // ajoute à la fin
nombres.length;                // 4</code></pre>
<h3>Trois méthodes essentielles</h3>
<pre><code>const doubles = nombres.map(n =&gt; n * 2);
const grands  = nombres.filter(n =&gt; n &gt; 10);
const total   = nombres.reduce((somme, n) =&gt; somme + n, 0);</code></pre>
<ul>
  <li><strong>map</strong> transforme chaque élément et renvoie un nouveau tableau</li>
  <li><strong>filter</strong> garde les éléments qui satisfont une condition</li>
  <li><strong>reduce</strong> combine tous les éléments en une seule valeur</li>
</ul>
<p>Ces trois méthodes ne modifient pas le tableau d''origine : elles en renvoient un nouveau.</p>', '', '', 60, 3, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '59588471-8D53-5557-8EDA-B501910F8BC1');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'A5DA4A27-635F-51AA-81D3-FA60B942FA71', 'Le DOM et les événements', '<h3>Sélectionner un élément</h3>
<pre><code>const bouton = document.querySelector("#valider");
const cartes = document.querySelectorAll(".carte");</code></pre>
<h3>Modifier la page</h3>
<pre><code>titre.textContent = "Nouveau titre";
bouton.classList.add("actif");
bouton.disabled = true;</code></pre>
<p>Préférez <strong>textContent</strong> à <code>innerHTML</code> : insérer du HTML venant de l''utilisateur ouvre une faille de sécurité appelée <em>injection de script</em>.</p>
<h3>Réagir à une action</h3>
<pre><code>bouton.addEventListener("click", () =&gt; {
  console.log("cliqué");
});</code></pre>
<h4>Empêcher le comportement par défaut</h4>
<pre><code>formulaire.addEventListener("submit", (evenement) =&gt; {
  evenement.preventDefault();
  // traiter les données sans recharger la page
});</code></pre>', '', '', 60, 4, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'A5DA4A27-635F-51AA-81D3-FA60B942FA71');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '21CBCC95-8984-5C30-96A6-7A7F9DAB183C', 'Quel opérateur compare la valeur et le type ?', '===,==,=,!=', '===', 1, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '21CBCC95-8984-5C30-96A6-7A7F9DAB183C');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'CE505A8F-BDF4-540B-9B4B-487A03D16137', 'Laquelle de ces valeurs est considérée comme vraie dans une condition ?', 'Le tableau vide,La chaîne vide,Le nombre zéro,null', 'Le tableau vide', 1, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'CE505A8F-BDF4-540B-9B4B-487A03D16137');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '85B9D263-9ACF-502C-A8D0-00E8D3649D3A', 'Quelle méthode de tableau transforme chaque élément et renvoie un nouveau tableau ?', 'map,filter,reduce,push', 'map', 1, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '85B9D263-9ACF-502C-A8D0-00E8D3649D3A');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '6CBDE481-49F3-519E-9E8A-C8E26BB87754', 'Pourquoi préférer textContent à innerHTML ?', 'Pour éviter une injection de script,Parce que innerHTML n''existe plus,Parce que textContent est plus rapide à écrire,Parce que innerHTML ne fonctionne pas sur mobile', 'Pour éviter une injection de script', 1, 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'E11AA670-006C-5E21-B7F2-FFC0EAB8F07D')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '6CBDE481-49F3-519E-9E8A-C8E26BB87754');

-- TypeScript — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3', 'TypeScript — les bases', 'Ajouter un typage statique à JavaScript : types de base et inférence, interfaces et types littéraux, fonctions typées et génériques, puis gestion du null et configuration. JavaScript est un prérequis.', 'Programmation', 'Intermediaire', 180, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'B162052D-C907-5920-83CB-31752D784261', 'Pourquoi typer et types de base', '<h3>Le problème que TypeScript résout</h3>
<p>En JavaScript, cette erreur n''apparaît qu''à l''exécution, peut-être en production :</p>
<pre><code>function prix(montant) {
  return montant.toFixed(2);
}
prix("12");   // erreur seulement au moment de l''appel</code></pre>
<p>TypeScript la signale <strong>pendant l''écriture du code</strong>. Il se compile ensuite en JavaScript ordinaire : à l''exécution, les types ont disparu.</p>
<h3>Annoter un type</h3>
<pre><code>let nom: string = "Marie";
let age: number = 30;
let actif: boolean = true;
let notes: number[] = [12, 15, 18];</code></pre>
<h3>L''inférence</h3>
<pre><code>let ville = "Lyon";   // TypeScript déduit string</code></pre>
<p>Inutile d''annoter ce qui est évident. On annote surtout les <strong>paramètres</strong> et les <strong>retours de fonction</strong>, là où l''inférence ne peut rien deviner.</p>
<h4>Le type any</h4>
<p><code>any</code> désactive toute vérification. Il annule l''intérêt de TypeScript : réservez-le aux cas vraiment exceptionnels.</p>', '', '', 45, 1, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'B162052D-C907-5920-83CB-31752D784261');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'C340D62F-6DDF-5EEC-B448-80855CC313CA', 'Interfaces et types littéraux', '<h3>Décrire la forme d''un objet</h3>
<pre><code>interface Utilisateur {
  id: number;
  nom: string;
  email?: string;        // propriété optionnelle
  readonly cree: Date;   // non modifiable après création
}</code></pre>
<pre><code>const marie: Utilisateur = {
  id: 1,
  nom: "Marie",
  cree: new Date()
};</code></pre>
<h3>Les types littéraux et unions</h3>
<pre><code>type Statut = "brouillon" | "publie" | "archive";

let etat: Statut = "publie";
// let etat: Statut = "supprime";  erreur détectée</code></pre>
<p>C''est l''une des fonctions les plus utiles de TypeScript : l''ensemble des valeurs possibles devient explicite, et l''éditeur les propose automatiquement.</p>
<h3>interface ou type ?</h3>
<p>Les deux se ressemblent. <code>interface</code> convient pour décrire la forme d''un objet et peut être étendue ; <code>type</code> est nécessaire pour les unions et les types calculés.</p>', '', '', 45, 2, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'C340D62F-6DDF-5EEC-B448-80855CC313CA');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '699050CF-0B6D-5CCB-9F55-EBF2890629D4', 'Fonctions et génériques', '<h3>Typer une fonction</h3>
<pre><code>function additionner(a: number, b: number): number {
  return a + b;
}

const saluer = (nom: string): string =&gt; `Bonjour ${nom}`;</code></pre>
<p>Une fonction qui ne renvoie rien a pour type de retour <code>void</code>.</p>
<h3>Les génériques</h3>
<p>Un générique permet d''écrire du code réutilisable sans perdre le type.</p>
<pre><code>function premier&lt;T&gt;(liste: T[]): T | undefined {
  return liste[0];
}

const n = premier([1, 2, 3]);        // number | undefined
const s = premier(["a", "b"]);       // string | undefined</code></pre>
<p><code>T</code> est un paramètre de type : il prend la valeur du type réellement passé. Sans générique, il aurait fallu écrire une fonction par type, ou retomber sur <code>any</code>.</p>', '', '', 45, 3, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '699050CF-0B6D-5CCB-9F55-EBF2890629D4');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '2EF62FD0-7E6C-5FAC-B873-1C9F938ADEA5', 'Null, undefined et configuration', '<h3>strictNullChecks</h3>
<p>Avec cette option activée, <code>null</code> et <code>undefined</code> ne sont plus acceptés partout : il faut les déclarer explicitement.</p>
<pre><code>function longueur(texte: string | null): number {
  if (texte === null) {
    return 0;
  }
  return texte.length;   // ici TypeScript sait que texte est une string
}</code></pre>
<p>Cette analyse s''appelle le <strong>narrowing</strong> : après le test, le compilateur restreint le type.</p>
<h3>Deux opérateurs pratiques</h3>
<pre><code>const taille = texte?.length;        // undefined si texte est null
const valeur = saisie ?? "defaut";   // defaut seulement si null ou undefined</code></pre>
<p>Attention à la différence avec <code>||</code> : <code>0 || "defaut"</code> donne <code>"defaut"</code> alors que <code>0 ?? "defaut"</code> donne <code>0</code>.</p>
<h3>tsconfig.json</h3>
<p>Ce fichier configure le compilateur. Activez <code>"strict": true</code> dès le départ : l''activer plus tard sur un projet existant demande beaucoup de corrections.</p>', '', '', 45, 4, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '2EF62FD0-7E6C-5FAC-B873-1C9F938ADEA5');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '555737E6-B917-52AD-8F81-FE894D3E998E', 'Que deviennent les types TypeScript après compilation ?', 'Ils disparaissent du JavaScript produit,Ils sont vérifiés à l''exécution,Ils sont convertis en commentaires,Ils sont stockés dans un fichier annexe', 'Ils disparaissent du JavaScript produit', 1, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '555737E6-B917-52AD-8F81-FE894D3E998E');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'B71BF3CA-39B0-5960-9F3F-B21DE93671E6', 'Quel symbole marque une propriété optionnelle dans une interface ?', '?,!,*,#', '?', 1, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'B71BF3CA-39B0-5960-9F3F-B21DE93671E6');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'F93295F7-BC0A-5107-B9B6-82C64D1C49BF', 'Que renvoie l''expression zéro suivi de deux points d''interrogation puis defaut ?', '0,defaut,undefined,null', '0', 1, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'F93295F7-BC0A-5107-B9B6-82C64D1C49BF');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '0DEFB0AF-8B03-5E09-BBFB-D413953AB601', 'À quoi sert un générique noté T ?', 'À écrire du code réutilisable en conservant le type,À rendre une propriété optionnelle,À désactiver la vérification de type,À déclarer une constante', 'À écrire du code réutilisable en conservant le type', 1, 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'DE6ECA39-80D5-52EF-97EB-1F01F512F1D3')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '0DEFB0AF-8B03-5E09-BBFB-D413953AB601');

-- Python — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT 'F8C61315-3699-57CB-B6F5-36F40E3C98C6', 'Python — les bases', 'Un premier langage accessible : syntaxe et indentation, variables et types, conditions et boucles, fonctions, puis listes et dictionnaires. Aucun prérequis en programmation.', 'Programmation', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '170DF37F-6FE3-5FA4-B6B8-A37B834E6846', 'Syntaxe et indentation', '<h3>L''indentation fait partie du langage</h3>
<p>Là où d''autres langages utilisent des accolades, Python utilise le <strong>décalage du texte</strong> pour délimiter les blocs.</p>
<pre><code>if age &gt;= 18:
    print("majeur")
    print("bienvenue")
print("fin")</code></pre>
<p>Les deux premiers <code>print</code> appartiennent au <code>if</code> parce qu''ils sont indentés. Le troisième s''exécute toujours.</p>
<p>La convention est de <strong>4 espaces</strong>, jamais de tabulations. Une indentation incohérente provoque une <code>IndentationError</code>.</p>
<h3>Afficher et commenter</h3>
<pre><code># ceci est un commentaire
print("Bonjour")
print("Vous avez", 20, "ans")</code></pre>
<h3>Lire une saisie</h3>
<pre><code>nom = input("Votre nom : ")
age = int(input("Votre âge : "))</code></pre>
<p><code>input</code> renvoie toujours du texte : <code>int()</code> est nécessaire pour obtenir un nombre.</p>', '', '', 60, 1, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '170DF37F-6FE3-5FA4-B6B8-A37B834E6846');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '51BAA4B1-4307-5D03-93E5-71FD4CC6C000', 'Variables et types', '<h3>Pas de déclaration de type</h3>
<pre><code>nom = "Marie"        # str
age = 30             # int
taille = 1.68        # float
actif = True         # bool</code></pre>
<p>Le type est déterminé par la valeur. <code>type(age)</code> le révèle à tout moment.</p>
<h3>Les chaînes de caractères</h3>
<pre><code>nom = "Marie"
print(f"Bonjour {nom}, vous avez {age} ans")

print(nom.upper())        # MARIE
print(len(nom))           # 5</code></pre>
<p>La forme <code>f"..."</code> est une <strong>f-string</strong> : elle insère des variables directement dans le texte.</p>
<h3>Opérations numériques</h3>
<pre><code>7 / 2      # 3.5   division
7 // 2     # 3     division entière
7 % 2      # 1     reste
2 ** 10    # 1024  puissance</code></pre>
<p>Attention : <code>/</code> renvoie toujours un nombre à virgule, même quand le résultat est entier.</p>', '', '', 60, 2, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '51BAA4B1-4307-5D03-93E5-71FD4CC6C000');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'B6ADEC19-7D42-5A4C-87F1-2F9A03BEECCC', 'Conditions, boucles et fonctions', '<h3>Les conditions</h3>
<pre><code>if note &gt;= 16:
    mention = "très bien"
elif note &gt;= 14:
    mention = "bien"
else:
    mention = "passable"</code></pre>
<p>Python écrit <strong>elif</strong> et non « else if ».</p>
<h3>Les boucles</h3>
<pre><code>for i in range(5):        # 0 1 2 3 4
    print(i)

for fruit in ["pomme", "poire"]:
    print(fruit)

while reste &gt; 0:
    reste -= 1</code></pre>
<p><code>range(5)</code> s''arrête <strong>avant</strong> 5. <code>range(1, 6)</code> donne 1 à 5.</p>
<h3>Les fonctions</h3>
<pre><code>def additionner(a, b):
    return a + b

def saluer(nom, politesse="Bonjour"):
    return f"{politesse} {nom}"

saluer("Marie")                  # Bonjour Marie
saluer("Marie", "Salut")         # Salut Marie</code></pre>
<p><code>politesse</code> a une valeur par défaut : l''argument devient facultatif.</p>', '', '', 60, 3, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'B6ADEC19-7D42-5A4C-87F1-2F9A03BEECCC');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'E66A92EA-2233-51B8-9527-C993E0DE8F27', 'Listes et dictionnaires', '<h3>Les listes</h3>
<pre><code>notes = [12, 15, 18]

notes.append(20)        # ajoute à la fin
notes[0]                # 12  premier élément
notes[-1]               # 20  dernier élément
notes[1:3]              # [15, 18]  tranche
len(notes)              # 4</code></pre>
<p>Une liste est <strong>modifiable</strong> et ses éléments sont numérotés à partir de zéro.</p>
<h3>Les dictionnaires</h3>
<pre><code>personne = {
    "nom": "Marie",
    "age": 30
}

personne["ville"] = "Lyon"       # ajoute une clé
personne.get("pays", "inconnu")  # valeur par défaut si absent

for cle, valeur in personne.items():
    print(cle, valeur)</code></pre>
<p>Un dictionnaire associe une <strong>clé</strong> à une <strong>valeur</strong>. Accéder à une clé absente avec les crochets lève une <code>KeyError</code> ; <code>get</code> évite ce risque.</p>
<h3>Les compréhensions de liste</h3>
<pre><code>carres = [n * n for n in range(5)]        # [0, 1, 4, 9, 16]
pairs  = [n for n in notes if n % 2 == 0]</code></pre>', '', '', 60, 4, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'E66A92EA-2233-51B8-9527-C993E0DE8F27');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'BBF53873-2DBA-5993-AAF8-7ECDFA3FA383', 'Comment Python délimite-t-il un bloc de code ?', 'Par l''indentation,Par des accolades,Par des parenthèses,Par un point-virgule', 'Par l''indentation', 1, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'BBF53873-2DBA-5993-AAF8-7ECDFA3FA383');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'B88E962D-0521-5D11-80EF-3DD2DD27A977', 'Que renvoie l''expression range avec l''argument 5 ?', 'Les nombres de 0 à 4,Les nombres de 1 à 5,Les nombres de 0 à 5,Les nombres de 1 à 4', 'Les nombres de 0 à 4', 1, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'B88E962D-0521-5D11-80EF-3DD2DD27A977');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'B4CA3A60-1581-583D-AB6A-6DE69173B1F8', 'Quel type renvoie toujours la fonction input ?', 'str,int,float,bool', 'str', 1, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'B4CA3A60-1581-583D-AB6A-6DE69173B1F8');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'B00B18C9-B0FF-58F6-9387-9011227CD752', 'Quelle méthode d''un dictionnaire évite une erreur si la clé est absente ?', 'get,keys,items,append', 'get', 1, 'F8C61315-3699-57CB-B6F5-36F40E3C98C6'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F8C61315-3699-57CB-B6F5-36F40E3C98C6')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'B00B18C9-B0FF-58F6-9387-9011227CD752');

-- C — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT 'F263242B-A86C-5AB7-B188-C2272A45C24B', 'C — les bases', 'Le langage historique des systèmes : structure d''un programme, types et variables, conditions et boucles, fonctions, puis pointeurs et tableaux. Exigeant mais formateur : il montre ce qui se passe réellement en mémoire.', 'Programmation', 'Intermediaire', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '5DB3C148-7F21-5255-9A0E-358E8E236972', 'Premier programme et compilation', '<h3>Un programme minimal</h3>
<pre><code>#include &lt;stdio.h&gt;

int main(void) {
    printf("Bonjour\n");
    return 0;
}</code></pre>
<ul>
  <li><code>#include</code> charge une bibliothèque ; <code>stdio.h</code> fournit l''affichage</li>
  <li><code>main</code> est le point d''entrée : l''exécution commence toujours là</li>
  <li><code>return 0</code> signale au système que tout s''est bien passé</li>
  <li><code>\n</code> est un saut de ligne</li>
</ul>
<h3>Compiler</h3>
<pre><code>gcc programme.c -o programme
./programme</code></pre>
<p>Contrairement à Python ou JavaScript, le C est <strong>compilé</strong> : le code source est traduit en instructions machine avant d''être exécuté. Les erreurs de syntaxe sont donc détectées avant le lancement.</p>
<p>Activez systématiquement les avertissements : <code>gcc -Wall -Wextra</code>. Ils révèlent quantité de bugs silencieux.</p>', '', '', 60, 1, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '5DB3C148-7F21-5255-9A0E-358E8E236972');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'AB3BC281-1686-502A-96CD-EFED89362DAC', 'Types et variables', '<h3>Déclarer avec un type</h3>
<pre><code>int age = 30;
float taille = 1.68f;
double precis = 3.14159;
char lettre = ''A'';</code></pre>
<p>En C, le type est <strong>obligatoire</strong> et ne change jamais.</p>
<h3>Il n''y a pas de booléen natif</h3>
<p>Historiquement, le C utilise des entiers : <strong>0 est faux</strong>, toute autre valeur est vraie. Depuis C99, <code>#include &lt;stdbool.h&gt;</code> fournit <code>bool</code>, <code>true</code> et <code>false</code>.</p>
<h3>Afficher avec printf</h3>
<pre><code>printf("Age : %d\n", age);
printf("Taille : %.2f\n", taille);
printf("Lettre : %c\n", lettre);
printf("Texte : %s\n", "bonjour");</code></pre>
<p><strong>Le format doit correspondre au type.</strong> Utiliser <code>%d</code> pour un <code>double</code> produit un résultat incohérent, sans que le programme ne plante forcément : c''est une source de bugs difficiles.</p>
<h3>Taille et dépassement</h3>
<p>Un <code>int</code> occupe généralement 4 octets, soit environ ±2 milliards. Dépasser cette limite ne provoque pas d''erreur : la valeur « boucle » silencieusement.</p>', '', '', 60, 2, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'AB3BC281-1686-502A-96CD-EFED89362DAC');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '15ACF2F0-1FD5-5FDE-9247-64C415D9EAD1', 'Conditions, boucles et fonctions', '<h3>Conditions</h3>
<pre><code>if (age &gt;= 18) {
    printf("majeur\n");
} else {
    printf("mineur\n");
}</code></pre>
<h4>Le piège du simple égal</h4>
<pre><code>if (x = 5)   // affecte 5 à x puis teste 5 : toujours vrai
if (x == 5)  // compare</code></pre>
<p>Cette confusion compile sans erreur. C''est l''un des bugs les plus coûteux de l''histoire du C.</p>
<h3>Boucles</h3>
<pre><code>for (int i = 0; i &lt; 5; i++) {
    printf("%d\n", i);
}

while (reste &gt; 0) {
    reste--;
}</code></pre>
<h3>Fonctions</h3>
<pre><code>int additionner(int a, int b) {
    return a + b;
}</code></pre>
<p>Le type de retour précède le nom. Une fonction qui ne renvoie rien a le type <code>void</code>. Elle doit être déclarée <strong>avant</strong> son utilisation, d''où les prototypes placés en tête de fichier.</p>', '', '', 60, 3, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '15ACF2F0-1FD5-5FDE-9247-64C415D9EAD1');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '0271F95A-A1F1-594B-8FFE-C9FA725DB98E', 'Pointeurs et tableaux', '<h3>Une variable a une adresse</h3>
<pre><code>int age = 30;
int *pointeur = &amp;age;    // adresse de age

printf("%d\n", age);       // 30
printf("%d\n", *pointeur); // 30  valeur à cette adresse</code></pre>
<ul>
  <li><code>&amp;</code> donne l''<strong>adresse</strong> d''une variable</li>
  <li><code>*</code> donne la <strong>valeur</strong> stockée à une adresse</li>
</ul>
<h3>À quoi ça sert</h3>
<p>Sans pointeur, une fonction reçoit une copie et ne peut pas modifier la variable d''origine :</p>
<pre><code>void doubler(int *n) {
    *n = *n * 2;
}

int valeur = 5;
doubler(&amp;valeur);   // valeur vaut maintenant 10</code></pre>
<h3>Tableaux et chaînes</h3>
<pre><code>int notes[3] = {12, 15, 18};
char nom[] = "Marie";</code></pre>
<p>Le nom d''un tableau est l''adresse de son premier élément. Une chaîne est un tableau de caractères terminé par le caractère nul <code>\0</code>.</p>
<p><strong>Aucune vérification des bornes.</strong> Écrire dans <code>notes[10]</code> compile et s''exécute, en corrompant la mémoire voisine. C''est la cause historique de nombreuses failles de sécurité.</p>', '', '', 60, 4, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '0271F95A-A1F1-594B-8FFE-C9FA725DB98E');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'E55F48D8-0BD1-54F2-BC2F-185E28B9DDAD', 'Quel opérateur donne l''adresse d''une variable en C ?', '&,*,#,@', '&', 1, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'E55F48D8-0BD1-54F2-BC2F-185E28B9DDAD');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '08717DDD-B23E-5667-B557-A72DD88EAD8B', 'Que vaut la condition écrite avec un simple signe égal entre x et 5 ?', 'Elle affecte puis est toujours vraie,Elle compare correctement,Elle provoque une erreur de compilation,Elle est toujours fausse', 'Elle affecte puis est toujours vraie', 1, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '08717DDD-B23E-5667-B557-A72DD88EAD8B');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '8111A429-DEB4-586D-9132-F682D919881E', 'Quelle valeur est considérée comme fausse en C ?', '0,1,-1,Toute valeur négative', '0', 1, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '8111A429-DEB4-586D-9132-F682D919881E');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '9F6747B6-0536-5B8D-9D2D-D6F92AEF8BB8', 'Que se passe-t-il si on écrit au-delà de la fin d''un tableau ?', 'La mémoire voisine est corrompue sans erreur,Le compilateur refuse de compiler,Le tableau s''agrandit automatiquement,Une exception est levée', 'La mémoire voisine est corrompue sans erreur', 1, 'F263242B-A86C-5AB7-B188-C2272A45C24B'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'F263242B-A86C-5AB7-B188-C2272A45C24B')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '9F6747B6-0536-5B8D-9D2D-D6F92AEF8BB8');

-- C++ — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT 'B430F975-92AC-5362-9B10-53721FAA4FCE', 'C++ — les bases', 'Du C vers la programmation objet : entrées-sorties et références, classes et encapsulation, constructeurs et gestion de la mémoire, puis la bibliothèque standard. Des notions de C aident mais ne sont pas indispensables.', 'Programmation', 'Intermediaire', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '77F2C006-9EB3-5D26-AD41-A33F089C7061', 'Premier programme et références', '<h3>Entrées et sorties</h3>
<pre><code>#include &lt;iostream&gt;

int main() {
    std::cout &lt;&lt; "Bonjour" &lt;&lt; std::endl;

    int age;
    std::cin &gt;&gt; age;
    return 0;
}</code></pre>
<p><code>std::</code> indique l''espace de noms standard. En petit programme, <code>using namespace std;</code> l''évite, mais c''est déconseillé dans un fichier d''en-tête car cela provoque des collisions de noms.</p>
<h3>Les références</h3>
<pre><code>void doubler(int &amp;n) {
    n = n * 2;
}

int valeur = 5;
doubler(valeur);   // vaut 10 : pas besoin de &amp; à l''appel</code></pre>
<p>Une <strong>référence</strong> est un alias vers une variable existante. Plus sûre qu''un pointeur : elle ne peut pas être nulle ni être réassignée.</p>
<h3>Passer un gros objet sans le copier</h3>
<pre><code>void afficher(const std::string &amp;texte);</code></pre>
<p><code>const</code> garantit que la fonction ne modifiera pas l''objet, et <code>&amp;</code> évite une copie coûteuse. C''est la signature idiomatique en C++.</p>', '', '', 60, 1, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '77F2C006-9EB3-5D26-AD41-A33F089C7061');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '3539EB70-7C51-5023-8E07-CA03A75DBBAD', 'Classes et encapsulation', '<h3>Définir une classe</h3>
<pre><code>class CompteBancaire {
private:
    double solde;

public:
    void deposer(double montant) {
        if (montant &gt; 0) {
            solde += montant;
        }
    }

    double getSolde() const {
        return solde;
    }
};</code></pre>
<h3>Public et private</h3>
<ul>
  <li><strong>private</strong> — accessible uniquement depuis la classe. C''est le défaut pour <code>class</code>.</li>
  <li><strong>public</strong> — accessible de l''extérieur</li>
  <li><strong>protected</strong> — accessible aussi aux classes dérivées</li>
</ul>
<p>Garder les données en <code>private</code> est l''<strong>encapsulation</strong> : l''état ne peut être modifié que par des méthodes qui en contrôlent la validité. Ici, impossible de déposer un montant négatif.</p>
<h3>Le mot-clé const sur une méthode</h3>
<p><code>double getSolde() const</code> promet que la méthode ne modifie pas l''objet. Le compilateur le vérifie, et cela permet d''appeler la méthode sur un objet constant.</p>', '', '', 60, 2, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '3539EB70-7C51-5023-8E07-CA03A75DBBAD');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '7E87C408-9977-58DC-B1E4-1D2A0BF708BB', 'Constructeurs et mémoire', '<h3>Le constructeur</h3>
<pre><code>class Point {
    int x, y;
public:
    Point(int abscisse, int ordonnee) : x(abscisse), y(ordonnee) {}
};

Point p(3, 4);</code></pre>
<p>La partie après les deux-points est la <strong>liste d''initialisation</strong>. Elle construit directement les membres, plus efficacement qu''une affectation dans le corps.</p>
<h3>Pile et tas</h3>
<pre><code>Point a(1, 2);                 // sur la pile : détruit automatiquement
Point *b = new Point(3, 4);    // sur le tas : à libérer soi-même
delete b;</code></pre>
<p>Oublier le <code>delete</code> provoque une <strong>fuite de mémoire</strong>.</p>
<h3>La solution moderne</h3>
<pre><code>#include &lt;memory&gt;

auto c = std::make_unique&lt;Point&gt;(5, 6);
// libéré automatiquement en fin de portée</code></pre>
<p>Les <strong>pointeurs intelligents</strong> libèrent la mémoire tout seuls. En C++ moderne, on évite <code>new</code> et <code>delete</code> écrits à la main.</p>', '', '', 60, 3, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '7E87C408-9977-58DC-B1E4-1D2A0BF708BB');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'D8D4EFFC-6EC2-5BED-865E-E9B8E9708358', 'La bibliothèque standard', '<h3>string</h3>
<pre><code>#include &lt;string&gt;

std::string nom = "Marie";
nom += " Martin";
std::cout &lt;&lt; nom.length();</code></pre>
<p>Bien plus sûr que les tableaux de caractères du C : la taille est gérée automatiquement.</p>
<h3>vector</h3>
<pre><code>#include &lt;vector&gt;

std::vector&lt;int&gt; notes = {12, 15, 18};
notes.push_back(20);

for (int note : notes) {
    std::cout &lt;&lt; note &lt;&lt; " ";
}</code></pre>
<p>Un <code>vector</code> est un tableau de taille variable. C''est le conteneur à utiliser par défaut.</p>
<h3>map</h3>
<pre><code>#include &lt;map&gt;

std::map&lt;std::string, int&gt; ages;
ages["Marie"] = 30;</code></pre>
<p>Une <code>map</code> associe une clé à une valeur, en gardant les clés triées.</p>
<h3>Les templates</h3>
<pre><code>template&lt;typename T&gt;
T maximum(T a, T b) {
    return a &gt; b ? a : b;
}</code></pre>
<p>Une seule fonction fonctionne pour tous les types comparables, sans perte de performance : le compilateur génère une version par type utilisé.</p>', '', '', 60, 4, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'D8D4EFFC-6EC2-5BED-865E-E9B8E9708358');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '03CBEBE2-0AED-503F-AAA6-21B1E87A3E2F', 'Quel avantage une référence a-t-elle sur un pointeur ?', 'Elle ne peut pas être nulle,Elle occupe moins de mémoire,Elle est plus rapide à écrire,Elle peut être réassignée', 'Elle ne peut pas être nulle', 1, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '03CBEBE2-0AED-503F-AAA6-21B1E87A3E2F');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'F4D7F114-B756-5DA7-8B06-4AE8B1689536', 'Quelle est la visibilité par défaut des membres d''une classe en C++ ?', 'private,public,protected,internal', 'private', 1, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'F4D7F114-B756-5DA7-8B06-4AE8B1689536');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '027E0D34-C146-58C2-B1E7-05BF4D01256E', 'Que se passe-t-il si on oublie delete après un new ?', 'Une fuite de mémoire,Une erreur de compilation,Le programme s''arrête,La mémoire est libérée automatiquement', 'Une fuite de mémoire', 1, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '027E0D34-C146-58C2-B1E7-05BF4D01256E');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'D3873FED-266F-56D7-97F8-E0E82F4D4FBD', 'Quel conteneur standard représente un tableau de taille variable ?', 'vector,map,string,array', 'vector', 1, 'B430F975-92AC-5362-9B10-53721FAA4FCE'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'B430F975-92AC-5362-9B10-53721FAA4FCE')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'D3873FED-266F-56D7-97F8-E0E82F4D4FBD');

-- C# — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141', 'C# — les bases', 'Le langage principal de la plateforme .NET : syntaxe et types, classes et propriétés, collections et LINQ, puis gestion des erreurs et asynchrone. Accessible à un débutant motivé.', 'Programmation', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '95666E16-FD98-5EBE-82BF-2E597532156D', 'Premier programme et types', '<h3>Un programme minimal</h3>
<pre><code>Console.WriteLine("Bonjour");</code></pre>
<p>Depuis .NET 6, les <em>top-level statements</em> permettent d''écrire directement le code. La forme complète reste utile à connaître :</p>
<pre><code>namespace MonApp;

class Program
{
    static void Main(string[] args)
    {
        Console.WriteLine("Bonjour");
    }
}</code></pre>
<h3>Les types</h3>
<pre><code>int age = 30;
double taille = 1.68;
decimal prix = 19.99m;
string nom = "Marie";
bool actif = true;</code></pre>
<p><strong>Utilisez <code>decimal</code> pour l''argent</strong> : <code>double</code> introduit des erreurs d''arrondi inacceptables en comptabilité.</p>
<h3>var et interpolation</h3>
<pre><code>var ville = "Lyon";                       // le type reste string
Console.WriteLine($"Bonjour {nom}");      // interpolation</code></pre>
<p><code>var</code> ne rend pas le type dynamique : il est déduit à la compilation et ne change plus.</p>', '', '', 60, 1, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '95666E16-FD98-5EBE-82BF-2E597532156D');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'BC1498A9-A735-5B55-8902-292BB256F0AB', 'Classes et propriétés', '<h3>Une classe</h3>
<pre><code>public class Etudiant
{
    public int Id { get; set; }
    public string Nom { get; set; } = string.Empty;
    public DateTime Inscription { get; init; }

    public string NomComplet =&gt; $"{Nom} ({Id})";

    public void Inscrire(string cours)
    {
        Console.WriteLine($"{Nom} inscrit à {cours}");
    }
}</code></pre>
<h3>Les propriétés</h3>
<ul>
  <li><code>get; set;</code> — lecture et écriture</li>
  <li><code>get;</code> seul — lecture uniquement</li>
  <li><code>init;</code> — affectable seulement à la construction</li>
</ul>
<p>Une propriété ressemble à un champ mais passe par des méthodes : on peut y ajouter une validation sans changer le code appelant.</p>
<h3>Les types nullables</h3>
<pre><code>string? description = null;   // autorisé
string titre = null;          // avertissement</code></pre>
<p>Le point d''interrogation indique qu''une référence peut être nulle. Activé par défaut dans les projets récents, ce mécanisme évite beaucoup de <code>NullReferenceException</code>.</p>', '', '', 60, 2, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'BC1498A9-A735-5B55-8902-292BB256F0AB');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '83BC5E38-54FB-52DD-8CDE-A90FD5D48DBB', 'Collections et LINQ', '<h3>Les collections</h3>
<pre><code>var notes = new List&lt;int&gt; { 12, 15, 18 };
notes.Add(20);

var ages = new Dictionary&lt;string, int&gt;();
ages["Marie"] = 30;</code></pre>
<h3>LINQ</h3>
<p>LINQ interroge une collection avec une syntaxe proche du SQL.</p>
<pre><code>var bonnesNotes = notes
    .Where(n =&gt; n &gt;= 15)
    .OrderByDescending(n =&gt; n)
    .ToList();

var moyenne = notes.Average();
var total   = notes.Count();
var premier = notes.FirstOrDefault(n =&gt; n &gt; 100);   // 0 si rien</code></pre>
<h3>Exécution différée</h3>
<p>Une requête LINQ ne s''exécute pas à l''écriture mais au moment du parcours, par exemple lors de l''appel à <code>ToList()</code>. Sur une base de données via Entity Framework, c''est ce qui permet de traduire la requête en SQL et de ne ramener que les lignes utiles.</p>
<p>Préférez <code>FirstOrDefault</code> à <code>First</code> quand l''absence de résultat est possible : <code>First</code> lève une exception.</p>', '', '', 60, 3, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '83BC5E38-54FB-52DD-8CDE-A90FD5D48DBB');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'C0A57EE6-7B62-5318-B50B-84402754BB55', 'Erreurs et asynchrone', '<h3>Gérer les exceptions</h3>
<pre><code>try
{
    var contenu = File.ReadAllText("donnees.txt");
}
catch (FileNotFoundException ex)
{
    Console.WriteLine($"Fichier introuvable : {ex.Message}");
}
finally
{
    Console.WriteLine("Terminé");
}</code></pre>
<p>Attrapez les exceptions <strong>précises</strong> que vous savez traiter. Un <code>catch</code> général qui avale toutes les erreurs masque les vrais problèmes.</p>
<h3>async et await</h3>
<pre><code>public async Task&lt;string&gt; ChargerAsync(string url)
{
    using var client = new HttpClient();
    var reponse = await client.GetStringAsync(url);
    return reponse;
}</code></pre>
<ul>
  <li><code>async</code> marque une méthode asynchrone</li>
  <li><code>await</code> attend sans bloquer le thread</li>
  <li>le retour est <code>Task</code> ou <code>Task&lt;T&gt;</code></li>
</ul>
<p>Pendant l''attente, le thread sert d''autres requêtes. C''est ce qui permet à une API de tenir la charge sans multiplier les threads.</p>
<p><strong>Ne jamais écrire</strong> <code>.Result</code> ou <code>.Wait()</code> sur une tâche : cela peut bloquer définitivement l''application.</p>', '', '', 60, 4, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'C0A57EE6-7B62-5318-B50B-84402754BB55');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '436A3260-7845-5B94-ADB6-862A71D7E6A6', 'Quel type utiliser pour représenter un montant monétaire ?', 'decimal,double,float,int', 'decimal', 1, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '436A3260-7845-5B94-ADB6-862A71D7E6A6');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'F916BE6D-73D2-5681-AEDF-283F6B839C16', 'Que signifie le point d''interrogation après un type comme string ?', 'La référence peut être nulle,Le type est générique,La valeur est optionnelle à la construction,Le type est dynamique', 'La référence peut être nulle', 1, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'F916BE6D-73D2-5681-AEDF-283F6B839C16');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'A860C8E2-AF09-53C2-9406-5F33F1A883F0', 'Quand une requête LINQ s''exécute-t-elle ?', 'Au moment du parcours,Dès son écriture,À la compilation,À la fermeture du programme', 'Au moment du parcours', 1, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'A860C8E2-AF09-53C2-9406-5F33F1A883F0');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '88107DB0-078F-575E-BB8F-33B0D615BA85', 'Que renvoie FirstOrDefault si aucun élément ne correspond ?', 'La valeur par défaut du type,Une exception,null uniquement,Le premier élément', 'La valeur par défaut du type', 1, '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '3DB9112E-9A4B-5CBF-BB6A-A87D1F069141')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '88107DB0-078F-575E-BB8F-33B0D615BA85');

-- VB.NET — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT 'A0448658-331F-5DA7-9534-F69BFDA23ED5', 'VB.NET — les bases', 'Visual Basic .NET : syntaxe verbeuse et lisible, types et variables, structures de contrôle, procédures et fonctions, puis classes et collections. Un bon premier langage, très utilisé en gestion et dans les applications métier.', 'Programmation', 'Debutant', 180, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '3BE4EE3A-0E36-5EDC-8FAA-18993C6F18D4', 'Syntaxe et premier programme', '<h3>Un programme minimal</h3>
<pre><code>Module Program
    Sub Main()
        Console.WriteLine("Bonjour")
    End Sub
End Module</code></pre>
<h3>Ce qui distingue VB.NET</h3>
<ul>
  <li>Les blocs se ferment par un mot-clé : <code>End Sub</code>, <code>End If</code>, <code>Next</code></li>
  <li>Pas de point-virgule en fin de ligne</li>
  <li>La casse est <strong>ignorée</strong> : <code>Nom</code> et <code>nom</code> désignent la même variable</li>
  <li>Le commentaire commence par une apostrophe</li>
</ul>
<pre><code>'' ceci est un commentaire</code></pre>
<h3>Une option à activer</h3>
<pre><code>Option Strict On</code></pre>
<p>Sans elle, VB.NET effectue des conversions implicites qui masquent des erreurs. <strong>Activez-la toujours</strong> : vous obtenez une vérification de type comparable à celle de C#.</p>
<p>VB.NET et C# produisent le même code intermédiaire et accèdent aux mêmes bibliothèques .NET. Le choix entre les deux est surtout une affaire de goût et d''historique d''entreprise.</p>', '', '', 45, 1, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '3BE4EE3A-0E36-5EDC-8FAA-18993C6F18D4');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '902E4BE1-5867-59B9-8A4E-AB8DD03158B0', 'Variables et opérateurs', '<h3>Déclarer</h3>
<pre><code>Dim age As Integer = 30
Dim taille As Double = 1.68
Dim prix As Decimal = 19.99D
Dim nom As String = "Marie"
Dim actif As Boolean = True

Const TVA As Double = 0.2</code></pre>
<p><code>Dim</code> introduit une variable, <code>Const</code> une constante. Le type suit le mot-clé <code>As</code>.</p>
<h3>Les opérateurs</h3>
<ul>
  <li><code>&amp;</code> — concaténation de texte</li>
  <li><code>\</code> — division entière</li>
  <li><code>Mod</code> — reste</li>
  <li><code>^</code> — puissance</li>
</ul>
<pre><code>Dim message As String = "Bonjour " &amp; nom
Dim reste As Integer = 7 Mod 2        '' 1</code></pre>
<p>Utilisez <code>&amp;</code> et non <code>+</code> pour assembler du texte : <code>+</code> peut tenter une addition numérique.</p>
<h3>Comparer et combiner</h3>
<p>VB.NET écrit les opérateurs logiques en toutes lettres : <code>And</code>, <code>Or</code>, <code>Not</code>. Préférez <code>AndAlso</code> et <code>OrElse</code>, qui n''évaluent la seconde condition que si nécessaire.</p>', '', '', 45, 2, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '902E4BE1-5867-59B9-8A4E-AB8DD03158B0');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'B09A32D7-A48E-51BA-8020-BB86D4C602FE', 'Conditions et boucles', '<h3>If</h3>
<pre><code>If age &gt;= 18 Then
    Console.WriteLine("majeur")
ElseIf age &gt;= 16 Then
    Console.WriteLine("presque")
Else
    Console.WriteLine("mineur")
End If</code></pre>
<h3>Select Case</h3>
<pre><code>Select Case note
    Case Is &gt;= 16
        mention = "très bien"
    Case 14 To 15
        mention = "bien"
    Case Else
        mention = "passable"
End Select</code></pre>
<p>Plus lisible qu''une longue suite de <code>ElseIf</code>, et <code>Case 14 To 15</code> exprime directement un intervalle.</p>
<h3>Boucles</h3>
<pre><code>For i As Integer = 1 To 5
    Console.WriteLine(i)
Next

For Each fruit As String In fruits
    Console.WriteLine(fruit)
Next

Do While reste &gt; 0
    reste -= 1
Loop</code></pre>
<p>Attention : <code>For i = 1 To 5</code> inclut la valeur 5, contrairement aux boucles à index de C# ou Java.</p>', '', '', 45, 3, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'B09A32D7-A48E-51BA-8020-BB86D4C602FE');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '66B3ADA7-B737-58FA-AAFA-F54D2B511056', 'Procédures, classes et collections', '<h3>Sub et Function</h3>
<pre><code>Sub Afficher(message As String)
    Console.WriteLine(message)
End Sub

Function Additionner(a As Integer, b As Integer) As Integer
    Return a + b
End Function</code></pre>
<p>Une <strong>Sub</strong> ne renvoie rien ; une <strong>Function</strong> renvoie une valeur, dont le type est indiqué après <code>As</code>.</p>
<h3>Une classe</h3>
<pre><code>Public Class Etudiant
    Public Property Id As Integer
    Public Property Nom As String

    Public Sub New(id As Integer, nom As String)
        Me.Id = id
        Me.Nom = nom
    End Sub

    Public Function Decrire() As String
        Return $"{Nom} ({Id})"
    End Function
End Class</code></pre>
<p><code>New</code> est le constructeur et <code>Me</code> désigne l''instance courante (l''équivalent de <code>this</code>).</p>
<h3>Collections</h3>
<pre><code>Dim notes As New List(Of Integer) From {12, 15, 18}
notes.Add(20)

Dim bonnes = notes.Where(Function(n) n &gt;= 15).ToList()</code></pre>
<p>LINQ fonctionne aussi en VB.NET : les fonctions anonymes s''écrivent avec <code>Function(...)</code>.</p>', '', '', 45, 4, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '66B3ADA7-B737-58FA-AAFA-F54D2B511056');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '7089072E-FC9D-5533-8D57-1D74AC6C9BD2', 'Quel opérateur assemble deux chaînes en VB.NET ?', '&,+,.,||', '&', 1, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '7089072E-FC9D-5533-8D57-1D74AC6C9BD2');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '7807953D-A57E-5A88-A652-F892987F89D5', 'Que fait l''instruction Option Strict On ?', 'Elle interdit les conversions implicites,Elle rend la casse significative,Elle active les commentaires,Elle accélère la compilation', 'Elle interdit les conversions implicites', 1, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '7807953D-A57E-5A88-A652-F892987F89D5');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '42D2FDC9-1B9B-5C5B-AFD6-E960DEA663B1', 'La boucle For i de 1 To 5 inclut-elle la valeur 5 ?', 'Oui,Non,Seulement avec Step,Seulement si i est Integer', 'Oui', 1, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '42D2FDC9-1B9B-5C5B-AFD6-E960DEA663B1');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '7428B809-67E2-5607-95F9-222D4C0912B2', 'Quelle est la différence entre Sub et Function ?', 'Function renvoie une valeur,Sub renvoie une valeur,Sub est plus rapide,Function ne prend pas de paramètres', 'Function renvoie une valeur', 1, 'A0448658-331F-5DA7-9534-F69BFDA23ED5'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = 'A0448658-331F-5DA7-9534-F69BFDA23ED5')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '7428B809-67E2-5607-95F9-222D4C0912B2');

-- Java — les bases (4 modules, 4 questions)
INSERT INTO "Courses" ("Id", "Title", "Description", "Category", "Level", "DurationMinutes", "ThumbnailUrl", "InstructorId", "CreatedAt", "IsPublished", "IsArchived", "Price", "Status")
SELECT '09EE7C55-721A-5C05-8D7B-36B9F62761F0', 'Java — les bases', 'Un langage objet très répandu en entreprise : structure d''une classe, types et variables, contrôle de flux, programmation objet, puis collections et exceptions. Accessible sans expérience préalable.', 'Programmation', 'Debutant', 240, '', (SELECT id FROM seed_author), NOW(), TRUE, FALSE, 0, 'Approved'
WHERE NOT EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '93ED8DEE-FCD4-5899-8EA0-B86C1426CEF3', 'Premier programme et compilation', '<h3>Tout vit dans une classe</h3>
<pre><code>public class Bonjour {
    public static void main(String[] args) {
        System.out.println("Bonjour");
    }
}</code></pre>
<p>En Java, il n''existe pas de code hors d''une classe. Le fichier doit porter le <strong>même nom que la classe publique</strong> : ici <code>Bonjour.java</code>.</p>
<h3>Compiler et exécuter</h3>
<pre><code>javac Bonjour.java
java Bonjour</code></pre>
<p>Java se compile en <em>bytecode</em>, exécuté ensuite par la machine virtuelle (JVM). C''est ce qui permet au même programme compilé de tourner sur Windows, Linux ou macOS.</p>
<h3>Décomposer la signature de main</h3>
<ul>
  <li><code>public</code> — accessible de partout</li>
  <li><code>static</code> — appelable sans créer d''objet</li>
  <li><code>void</code> — ne renvoie rien</li>
  <li><code>String[] args</code> — les arguments de la ligne de commande</li>
</ul>', '', '', 60, 1, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '93ED8DEE-FCD4-5899-8EA0-B86C1426CEF3');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT '39071368-8F39-5851-AD38-8726F4A2C5D8', 'Types et variables', '<h3>Types primitifs</h3>
<pre><code>int age = 30;
double taille = 1.68;
boolean actif = true;
char lettre = ''A'';
long grand = 10000000000L;</code></pre>
<p>Ces types ne sont pas des objets : ils stockent directement une valeur.</p>
<h3>Les objets</h3>
<pre><code>String nom = "Marie";
Integer compteur = 42;       // version objet de int</code></pre>
<h3>Comparer des chaînes : le piège</h3>
<pre><code>String a = new String("test");
String b = new String("test");

a == b          // false : compare les références
a.equals(b)     // true  : compare le contenu</code></pre>
<p><strong>Utilisez toujours <code>equals</code></strong> pour comparer des objets. <code>==</code> ne teste que l''identité des références.</p>
<h3>Conversion</h3>
<pre><code>int entier = (int) 3.9;                    // 3  troncature
int nombre = Integer.parseInt("42");
String texte = String.valueOf(42);</code></pre>
<p>La conversion d''un <code>double</code> vers <code>int</code> tronque sans arrondir : 3.9 devient 3.</p>', '', '', 60, 2, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = '39071368-8F39-5851-AD38-8726F4A2C5D8');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'EBEE680C-8213-5FB0-9ACF-197D8EF5F28C', 'Contrôle de flux', '<h3>Conditions</h3>
<pre><code>if (note &gt;= 16) {
    mention = "très bien";
} else if (note &gt;= 14) {
    mention = "bien";
} else {
    mention = "passable";
}</code></pre>
<h3>switch</h3>
<pre><code>switch (jour) {
    case 1 -&gt; nom = "lundi";
    case 2 -&gt; nom = "mardi";
    default -&gt; nom = "inconnu";
}</code></pre>
<p>La forme avec flèche, introduite récemment, évite l''oubli du <code>break</code> de l''ancienne syntaxe — une source classique de bugs.</p>
<h3>Boucles</h3>
<pre><code>for (int i = 0; i &lt; 5; i++) {
    System.out.println(i);
}

int[] notes = {12, 15, 18};
for (int note : notes) {
    System.out.println(note);
}

while (reste &gt; 0) {
    reste--;
}</code></pre>
<p>La boucle <code>for each</code> est préférable dès qu''on n''a pas besoin de l''indice : plus lisible et sans risque de dépassement.</p>', '', '', 60, 3, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'EBEE680C-8213-5FB0-9ACF-197D8EF5F28C');
INSERT INTO "Modules" ("Id", "Title", "Description", "VideoUrl", "SubtitlesUrl", "DurationMinutes", "Order", "CourseId")
SELECT 'A70B615C-80C6-55EF-B92E-C4481FA7DDEA', 'Objets, collections et exceptions', '<h3>Une classe</h3>
<pre><code>public class Etudiant {
    private String nom;
    private int age;

    public Etudiant(String nom, int age) {
        this.nom = nom;
        this.age = age;
    }

    public String getNom() {
        return nom;
    }
}</code></pre>
<p>Les champs sont <code>private</code> et l''accès passe par des méthodes : c''est l''encapsulation. <code>this</code> distingue le champ du paramètre de même nom.</p>
<h3>Collections</h3>
<pre><code>List&lt;String&gt; noms = new ArrayList&lt;&gt;();
noms.add("Marie");

Map&lt;String, Integer&gt; ages = new HashMap&lt;&gt;();
ages.put("Marie", 30);</code></pre>
<p>On déclare par l''<strong>interface</strong> (<code>List</code>, <code>Map</code>) et on instancie une implémentation : changer <code>ArrayList</code> pour <code>LinkedList</code> ne casse alors rien.</p>
<h3>Exceptions</h3>
<pre><code>try {
    int resultat = 10 / diviseur;
} catch (ArithmeticException e) {
    System.out.println("Division par zéro");
} finally {
    System.out.println("Terminé");
}</code></pre>
<p>Java distingue les exceptions <strong>vérifiées</strong>, que le compilateur oblige à traiter ou à déclarer, des exceptions non vérifiées comme <code>NullPointerException</code>.</p>', '', '', 60, 4, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Modules" WHERE "Id" = 'A70B615C-80C6-55EF-B92E-C4481FA7DDEA');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '9B58DC41-D377-57D9-9865-F2B53090595A', 'Comment compare-t-on le contenu de deux chaînes en Java ?', 'Avec equals,Avec ==,Avec compare,Avec =', 'Avec equals', 1, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '9B58DC41-D377-57D9-9865-F2B53090595A');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT '259F5A5D-9C3C-526B-8EBE-8A23DB7CA6DF', 'Que doit contenir le nom du fichier source d''une classe publique ?', 'Le même nom que la classe,Le nom du package,Le nom de la méthode main,N''importe quel nom', 'Le même nom que la classe', 1, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = '259F5A5D-9C3C-526B-8EBE-8A23DB7CA6DF');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'FC12C809-5C31-59AA-B92B-15AF72F64FB1', 'Que vaut la conversion de 3.9 vers un int ?', '3,4,3.9,Une erreur', '3', 1, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'FC12C809-5C31-59AA-B92B-15AF72F64FB1');
INSERT INTO "Questions" ("Id", "Text", "Options", "CorrectAnswer", "Points", "CourseId")
SELECT 'D5544F63-528F-5B91-A2AB-7809C00F4A9C', 'Pourquoi déclarer une variable par l''interface List plutôt que par ArrayList ?', 'Pour pouvoir changer d''implémentation,Parce que ArrayList est obsolète,Pour améliorer les performances,Parce que c''est obligatoire', 'Pour pouvoir changer d''implémentation', 1, '09EE7C55-721A-5C05-8D7B-36B9F62761F0'
WHERE EXISTS (SELECT 1 FROM "Courses" WHERE "Id" = '09EE7C55-721A-5C05-8D7B-36B9F62761F0')
  AND NOT EXISTS (SELECT 1 FROM "Questions" WHERE "Id" = 'D5544F63-528F-5B91-A2AB-7809C00F4A9C');

COMMIT;
