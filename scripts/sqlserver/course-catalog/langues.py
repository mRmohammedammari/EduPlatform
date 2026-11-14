# -*- coding: utf-8 -*-
"""Contenu des cours de langues. Partie 1/3 du generateur de seed."""

# Chaque cours : (guid_suffix, titre, categorie, niveau, duree_min, description, modules, questions)
# module  : (titre, duree_min, html)
# question: (texte, [options], bonne_reponse)   -- aucune virgule dans les options

LANGUES = [
    (
        "a1",
        "Français — les bases",
        "Langues",
        "Debutant",
        240,
        "Premiers pas en français : alphabet et prononciation, salutations, présentation de soi, "
        "articles et genre des noms, puis les verbes être et avoir au présent. "
        "Cours pensé pour un grand débutant, sans prérequis.",
        [
            ("Alphabet et prononciation", 60, """
<h3>L'alphabet français</h3>
<p>Le français utilise les 26 lettres de l'alphabet latin, auxquelles s'ajoutent des signes appelés <strong>accents</strong>.</p>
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
<p>Entraînez-vous à voix haute : <em>bonjour</em> / <em>bonne nuit</em> / <em>merci</em> / <em>s'il vous plaît</em>.</p>
"""),
            ("Saluer et se présenter", 60, """
<h3>Les salutations</h3>
<ul>
  <li><strong>Bonjour</strong> — du matin jusqu'en fin d'après-midi</li>
  <li><strong>Bonsoir</strong> — à partir du soir</li>
  <li><strong>Salut</strong> — familier, entre amis uniquement</li>
  <li><strong>Au revoir</strong> — pour partir</li>
</ul>
<h4>Se présenter</h4>
<p>Trois phrases suffisent pour une première rencontre :</p>
<ul>
  <li>Je m'appelle Marie.</li>
  <li>J'habite à Paris.</li>
  <li>Je suis étudiante.</li>
</ul>
<h4>Tu ou vous ?</h4>
<p>C'est une distinction importante en français. On dit <strong>tu</strong> à un ami ou à un enfant ; on dit <strong>vous</strong> à un inconnu, à une personne plus âgée ou dans un cadre professionnel. <em>Vous</em> sert aussi de pluriel dans tous les cas.</p>
<p>En cas de doute, utilisez <strong>vous</strong> : c'est toujours poli.</p>
"""),
            ("Les articles et le genre", 60, """
<h3>Chaque nom a un genre</h3>
<p>En français, un nom est soit <strong>masculin</strong>, soit <strong>féminin</strong>. Ce genre n'est pas logique : il s'apprend avec le mot.</p>
<h4>Les articles définis</h4>
<ul>
  <li><strong>le</strong> + nom masculin : <em>le livre</em></li>
  <li><strong>la</strong> + nom féminin : <em>la table</em></li>
  <li><strong>l'</strong> devant une voyelle : <em>l'ami</em> / <em>l'école</em></li>
  <li><strong>les</strong> au pluriel : <em>les livres</em> / <em>les tables</em></li>
</ul>
<h4>Les articles indéfinis</h4>
<ul>
  <li><strong>un</strong> livre (masculin)</li>
  <li><strong>une</strong> table (féminin)</li>
  <li><strong>des</strong> livres (pluriel)</li>
</ul>
<p><strong>Conseil pratique</strong> : n'apprenez jamais un nom seul. Apprenez toujours <em>une table</em> et non <em>table</em> : l'article vous rappelle le genre.</p>
"""),
            ("Être et avoir au présent", 60, """
<h3>Les deux verbes indispensables</h3>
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
  <li>j'<strong>ai</strong></li>
  <li>tu <strong>as</strong></li>
  <li>il / elle <strong>a</strong></li>
  <li>nous <strong>avons</strong></li>
  <li>vous <strong>avez</strong></li>
  <li>ils / elles <strong>ont</strong></li>
</ul>
<h4>Attention à l'âge</h4>
<p>En français on <strong>a</strong> un âge, on ne l'<em>est</em> pas. On dit <em>j'ai vingt ans</em>. Dire « je suis vingt ans » est une erreur fréquente chez les anglophones.</p>
"""),
        ],
        [
            ("Comment se prononce le « ç » dans le mot français ?",
             ["Comme un s", "Comme un k", "Comme un ch", "Il est muet"], "Comme un s"),
            ("Quel article accompagne le nom féminin table ?",
             ["la", "le", "un", "les"], "la"),
            ("Quelle est la forme correcte du verbe être à la deuxième personne du pluriel ?",
             ["vous êtes", "vous sommes", "vous est", "vous ont"], "vous êtes"),
            ("Comment dit-on son âge en français ?",
             ["J'ai vingt ans", "Je suis vingt ans", "J'ai vingt années", "Je fais vingt ans"],
             "J'ai vingt ans"),
        ],
    ),
    (
        "a2",
        "Anglais — les bases",
        "Langues",
        "Debutant",
        240,
        "Démarrer en anglais : salutations et présentation, le verbe to be, les pronoms, "
        "le présent simple et les questions courantes. "
        "Les explications sont en français, les exemples en anglais.",
        [
            ("Greetings and introductions", 60, """
<h3>Saluer en anglais</h3>
<ul>
  <li><strong>Hello</strong> / <strong>Hi</strong> — bonjour (hi est plus familier)</li>
  <li><strong>Good morning</strong> — jusqu'à midi</li>
  <li><strong>Good afternoon</strong> — de midi au soir</li>
  <li><strong>Good evening</strong> — le soir</li>
  <li><strong>Goodbye</strong> / <strong>Bye</strong> — au revoir</li>
</ul>
<h4>Se présenter</h4>
<ul>
  <li><em>My name is Marie.</em> — Je m'appelle Marie.</li>
  <li><em>I'm from France.</em> — Je viens de France.</li>
  <li><em>Nice to meet you.</em> — Enchanté.</li>
</ul>
<h4>Une bonne nouvelle</h4>
<p>L'anglais ne distingue pas <em>tu</em> et <em>vous</em> : <strong>you</strong> sert dans tous les cas, au singulier comme au pluriel, au formel comme au familier. C'est une difficulté du français que vous n'aurez pas ici.</p>
"""),
            ("The verb to be", 60, """
<h3>Le verbe to be (être)</h3>
<ul>
  <li>I <strong>am</strong> — je suis</li>
  <li>you <strong>are</strong> — tu es / vous êtes</li>
  <li>he / she / it <strong>is</strong> — il / elle est</li>
  <li>we <strong>are</strong> — nous sommes</li>
  <li>they <strong>are</strong> — ils / elles sont</li>
</ul>
<h4>Les formes contractées</h4>
<p>À l'oral et dans un écrit informel on contracte presque toujours :</p>
<ul>
  <li>I am → <strong>I'm</strong></li>
  <li>you are → <strong>you're</strong></li>
  <li>he is → <strong>he's</strong></li>
  <li>they are → <strong>they're</strong></li>
</ul>
<h4>L'âge se dit avec to be</h4>
<p>Contrairement au français qui utilise <em>avoir</em>, l'anglais utilise <strong>to be</strong> : <em>I am twenty years old</em>. Dire « I have twenty years » est une erreur typique des francophones.</p>
"""),
            ("The present simple", 60, """
<h3>Parler de ses habitudes</h3>
<p>Le présent simple décrit ce qui est vrai en général ou ce qu'on fait régulièrement.</p>
<ul>
  <li>I <strong>work</strong> in Paris.</li>
  <li>You <strong>speak</strong> French.</li>
  <li>She <strong>work<em>s</em></strong> in Paris.</li>
</ul>
<h4>La règle du s</h4>
<p>À la troisième personne du singulier (<em>he</em>, <em>she</em>, <em>it</em>), le verbe prend un <strong>s</strong>. C'est l'erreur la plus fréquente des débutants.</p>
<h4>La forme négative</h4>
<ul>
  <li>I <strong>do not</strong> work — I <strong>don't</strong> work</li>
  <li>She <strong>does not</strong> work — She <strong>doesn't</strong> work</li>
</ul>
<p>Remarquez : quand on utilise <em>doesn't</em>, le verbe principal perd son s. On dit <em>she doesn't work</em> et jamais « she doesn't works ».</p>
"""),
            ("Asking questions", 60, """
<h3>Poser une question</h3>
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
</ul>
"""),
        ],
        [
            ("Comment traduit-on « j'ai vingt ans » en anglais ?",
             ["I am twenty years old", "I have twenty years", "I have twenty years old",
              "I am twenty years"], "I am twenty years old"),
            ("Quelle est la forme correcte au présent simple ?",
             ["She works in Paris", "She work in Paris", "She working in Paris",
              "She is work in Paris"], "She works in Paris"),
            ("Quel auxiliaire utilise-t-on pour poser une question avec he ?",
             ["does", "do", "is", "are"], "does"),
            ("Que signifie le mot interrogatif where ?",
             ["où", "quand", "pourquoi", "comment"], "où"),
        ],
    ),
    (
        "a3",
        "Allemand — les bases",
        "Langues",
        "Debutant",
        240,
        "Débuter en allemand : prononciation et lettres particulières, salutations, "
        "les trois genres et leurs articles, le verbe sein et l'ordre des mots dans la phrase. "
        "Explications en français.",
        [
            ("Aussprache — la prononciation", 60, """
<h3>Des lettres propres à l'allemand</h3>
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
<p>L'allemand se prononce comme il s'écrit, bien plus régulièrement que le français ou l'anglais. Une fois les sons appris, vous pourrez lire presque n'importe quel mot à voix haute.</p>
<p>Autre règle à retenir dès maintenant : <strong>tous les noms communs prennent une majuscule</strong>, où qu'ils soient dans la phrase.</p>
"""),
            ("Begrüßung — saluer et se présenter", 60, """
<h3>Les salutations</h3>
<ul>
  <li><strong>Guten Morgen</strong> — bonjour (le matin)</li>
  <li><strong>Guten Tag</strong> — bonjour (la journée)</li>
  <li><strong>Guten Abend</strong> — bonsoir</li>
  <li><strong>Hallo</strong> — salut (familier)</li>
  <li><strong>Auf Wiedersehen</strong> — au revoir ; <strong>Tschüss</strong> en familier</li>
</ul>
<h4>Se présenter</h4>
<ul>
  <li><em>Ich heiße Marie.</em> — Je m'appelle Marie.</li>
  <li><em>Ich komme aus Frankreich.</em> — Je viens de France.</li>
  <li><em>Ich wohne in Berlin.</em> — J'habite à Berlin.</li>
</ul>
<h4>Du ou Sie ?</h4>
<p>Comme le français, l'allemand distingue le familier et le poli. <strong>du</strong> pour un proche, <strong>Sie</strong> pour un inconnu ou un supérieur. Notez que <em>Sie</em> poli s'écrit toujours avec une majuscule.</p>
"""),
            ("Die Artikel — trois genres", 60, """
<h3>Trois genres au lieu de deux</h3>
<p>L'allemand ajoute un genre neutre à côté du masculin et du féminin.</p>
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
<p>Le genre allemand ne correspond pas au genre français : <em>la table</em> est féminine en français mais <em>der Tisch</em> est masculin en allemand. Apprenez donc toujours le nom avec son article.</p>
"""),
            ("Sein und Wortstellung", 60, """
<h3>Le verbe sein (être)</h3>
<ul>
  <li>ich <strong>bin</strong></li>
  <li>du <strong>bist</strong></li>
  <li>er / sie / es <strong>ist</strong></li>
  <li>wir <strong>sind</strong></li>
  <li>ihr <strong>seid</strong></li>
  <li>sie / Sie <strong>sind</strong></li>
</ul>
<h3>La place du verbe</h3>
<p>C'est la règle la plus importante de la phrase allemande : dans une affirmation, <strong>le verbe conjugué occupe toujours la deuxième position</strong>.</p>
<ul>
  <li><em>Ich <strong>lerne</strong> heute Deutsch.</em></li>
  <li><em>Heute <strong>lerne</strong> ich Deutsch.</em></li>
</ul>
<p>Dans la seconde phrase, <em>heute</em> (aujourd'hui) passe en tête, et le sujet <em>ich</em> passe après le verbe. Le verbe, lui, ne bouge pas de la deuxième place.</p>
"""),
        ],
        [
            ("Quel article accompagne le nom neutre Buch ?",
             ["das", "der", "die", "ein"], "das"),
            ("Comment se prononce la lettre ß ?",
             ["Comme un s dur", "Comme un b", "Comme un z français", "Elle est muette"],
             "Comme un s dur"),
            ("Quelle est la forme du verbe sein avec du ?",
             ["bist", "bin", "ist", "sind"], "bist"),
            ("Dans une phrase affirmative allemande, où se place le verbe conjugué ?",
             ["En deuxième position", "Toujours en premier", "Toujours à la fin",
              "Juste après le sujet"], "En deuxième position"),
        ],
    ),
]
