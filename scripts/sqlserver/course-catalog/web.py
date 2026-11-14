# -*- coding: utf-8 -*-
"""Cours de programmation web. Partie 2/3 du generateur de seed."""

WEB = [
    (
        "b1",
        "HTML — structurer une page web",
        "Programmation",
        "Debutant",
        180,
        "Le langage de structure du web : balises et attributs, squelette d'un document, "
        "texte et liens, images, listes et tableaux, puis les formulaires. "
        "Aucun prérequis, c'est le point de départ de tout développement web.",
        [
            ("Balises et structure d'un document", 45, """
<h3>Qu'est-ce que le HTML ?</h3>
<p>HTML signifie <em>HyperText Markup Language</em>. Ce n'est pas un langage de programmation : il ne calcule rien et ne prend aucune décision. Il <strong>décrit la structure</strong> d'un document : ceci est un titre, ceci est un paragraphe, ceci est une liste.</p>
<h4>Une balise</h4>
<p>Une balise s'ouvre et se ferme. Le contenu se place entre les deux :</p>
<pre><code>&lt;p&gt;Ceci est un paragraphe.&lt;/p&gt;</code></pre>
<p>Certaines balises n'ont pas de contenu et ne se ferment pas, comme <code>&lt;br&gt;</code> (saut de ligne) ou <code>&lt;img&gt;</code>.</p>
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
<p>Le <strong>head</strong> contient les informations sur la page et n'est pas affiché. Le <strong>body</strong> contient tout ce que l'utilisateur voit.</p>
"""),
            ("Texte, liens et images", 45, """
<h3>Les titres</h3>
<p>Six niveaux existent de <code>&lt;h1&gt;</code> à <code>&lt;h6&gt;</code>. Ils forment un plan : on n'utilise qu'un seul <code>&lt;h1&gt;</code> par page et on ne saute pas de niveau.</p>
<h3>Mettre en valeur</h3>
<ul>
  <li><code>&lt;strong&gt;</code> — importance forte</li>
  <li><code>&lt;em&gt;</code> — emphase</li>
</ul>
<p>Évitez les anciennes balises <code>&lt;b&gt;</code> et <code>&lt;i&gt;</code> : elles décrivent une apparence et non un sens.</p>
<h3>Les liens</h3>
<pre><code>&lt;a href="https://exemple.fr"&gt;Visiter le site&lt;/a&gt;</code></pre>
<p>L'attribut <strong>href</strong> indique la destination. Le texte du lien doit décrire la cible : écrivez « Consulter le tarif » plutôt que « cliquez ici ».</p>
<h3>Les images</h3>
<pre><code>&lt;img src="chat.jpg" alt="Un chat roux endormi"&gt;</code></pre>
<p>L'attribut <strong>alt</strong> est obligatoire : il décrit l'image pour les lecteurs d'écran et s'affiche si l'image ne charge pas.</p>
"""),
            ("Listes et tableaux", 45, """
<h3>Les listes</h3>
<p>Liste non ordonnée, quand l'ordre n'a pas d'importance :</p>
<pre><code>&lt;ul&gt;
  &lt;li&gt;Pain&lt;/li&gt;
  &lt;li&gt;Lait&lt;/li&gt;
&lt;/ul&gt;</code></pre>
<p>Liste ordonnée, quand l'ordre compte :</p>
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
<p><code>&lt;th&gt;</code> désigne une cellule d'en-tête et <code>&lt;td&gt;</code> une cellule de données.</p>
"""),
            ("Les formulaires", 45, """
<h3>Collecter des informations</h3>
<pre><code>&lt;form action="/inscription" method="post"&gt;
  &lt;label for="email"&gt;Email&lt;/label&gt;
  &lt;input type="email" id="email" name="email" required&gt;
  &lt;button type="submit"&gt;Envoyer&lt;/button&gt;
&lt;/form&gt;</code></pre>
<h4>Le label est indispensable</h4>
<p>L'attribut <strong>for</strong> du label doit reprendre l'<strong>id</strong> du champ. Cela permet au lecteur d'écran d'annoncer le bon libellé, et un clic sur le texte place le curseur dans le champ.</p>
<h4>Quelques types de champ</h4>
<ul>
  <li><code>text</code> — texte libre</li>
  <li><code>email</code> — vérifie le format</li>
  <li><code>password</code> — masque la saisie</li>
  <li><code>number</code> — nombre</li>
  <li><code>checkbox</code> — case à cocher</li>
</ul>
<p><strong>Important</strong> : la validation du navigateur est un confort pour l'utilisateur, pas une sécurité. Les données doivent toujours être revalidées côté serveur.</p>
"""),
        ],
        [
            ("Quel attribut d'une balise img décrit l'image pour un lecteur d'écran ?",
             ["alt", "src", "title", "name"], "alt"),
            ("Quelle balise contient les éléments visibles par l'utilisateur ?",
             ["body", "head", "html", "title"], "body"),
            ("Quelle liste utiliser quand l'ordre des éléments compte ?",
             ["ol", "ul", "li", "dl"], "ol"),
            ("À quoi doit correspondre l'attribut for d'un label ?",
             ["À l'id du champ", "Au name du champ", "Au type du champ", "À la valeur du champ"],
             "À l'id du champ"),
        ],
    ),
    (
        "b2",
        "CSS — mettre en forme une page web",
        "Programmation",
        "Debutant",
        180,
        "Donner une apparence au HTML : sélecteurs et cascade, couleurs et texte, "
        "le modèle de boîte, puis la mise en page avec Flexbox et le responsive. "
        "Le cours HTML est un prérequis utile.",
        [
            ("Sélecteurs et cascade", 45, """
<h3>Lier le CSS au HTML</h3>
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
  <li><code>#menu</code> — l'élément avec <code>id="menu"</code></li>
  <li><code>.carte p</code> — les p situés dans un élément de classe carte</li>
</ul>
<h3>La spécificité</h3>
<p>Quand deux règles s'appliquent au même élément, la plus <strong>spécifique</strong> gagne : un id l'emporte sur une classe, qui l'emporte sur une balise. À spécificité égale, c'est la dernière écrite qui gagne.</p>
<p>Préférez les classes. Les id et le mot-clé <code>!important</code> rendent une feuille de style difficile à maintenir.</p>
"""),
            ("Couleurs et typographie", 45, """
<h3>Exprimer une couleur</h3>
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
<p>Une <code>line-height</code> d'environ 1.5 à 1.7 rend un texte long nettement plus lisible.</p>
<h3>Les variables CSS</h3>
<pre><code>:root {
  --couleur-principale: #6d28d9;
}

.bouton {
  background: var(--couleur-principale);
}</code></pre>
<p>Définir ses couleurs une seule fois évite de les répéter partout et permet de changer tout un thème en un endroit.</p>
<h4>Le contraste</h4>
<p>Un texte doit atteindre un rapport de contraste d'au moins <strong>4,5 pour 1</strong> avec son fond. Du gris clair sur blanc est illisible pour beaucoup de personnes.</p>
"""),
            ("Le modèle de boîte", 45, """
<h3>Quatre couches</h3>
<p>Tout élément HTML est une boîte composée, de l'intérieur vers l'extérieur :</p>
<ul>
  <li><strong>content</strong> — le contenu</li>
  <li><strong>padding</strong> — l'espace intérieur</li>
  <li><strong>border</strong> — la bordure</li>
  <li><strong>margin</strong> — l'espace extérieur</li>
</ul>
<h3>Le piège classique</h3>
<p>Par défaut, <code>width</code> ne décrit que le contenu : une boîte de 200px avec 20px de padding occupe en réalité 240px. D'où cette règle que presque tous les projets écrivent en tête de feuille :</p>
<pre><code>* {
  box-sizing: border-box;
}</code></pre>
<p>La largeur demandée inclut alors le padding et la bordure, ce qui est bien plus prévisible.</p>
<h3>display</h3>
<ul>
  <li><code>block</code> — occupe toute la largeur</li>
  <li><code>inline</code> — reste dans le flux du texte</li>
  <li><code>none</code> — retire l'élément de l'affichage</li>
</ul>
"""),
            ("Flexbox et responsive", 45, """
<h3>Flexbox</h3>
<p>Flexbox aligne des éléments sur une ligne ou une colonne.</p>
<pre><code>.barre {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
}</code></pre>
<ul>
  <li><strong>justify-content</strong> — répartition sur l'axe principal</li>
  <li><strong>align-items</strong> — alignement sur l'axe perpendiculaire</li>
  <li><strong>gap</strong> — espace entre les éléments</li>
</ul>
<h3>Les media queries</h3>
<pre><code>@media (max-width: 600px) {
  .grille {
    grid-template-columns: 1fr;
  }
}</code></pre>
<p>La règle s'applique uniquement si la condition est vraie. Ici, sous 600px de large, la grille passe à une seule colonne.</p>
<h4>Mobile first</h4>
<p>Écrivez d'abord le style pour petit écran, puis ajoutez des media queries pour les écrans plus larges. On obtient un CSS plus simple qu'en partant du bureau.</p>
"""),
        ],
        [
            ("Quel sélecteur cible les éléments ayant class égale à carte ?",
             [".carte", "#carte", "carte", "*carte"], ".carte"),
            ("Que fait la déclaration box-sizing avec la valeur border-box ?",
             ["Elle inclut padding et bordure dans la largeur",
              "Elle supprime les marges",
              "Elle ajoute une bordure à tous les éléments",
              "Elle centre l'élément"],
             "Elle inclut padding et bordure dans la largeur"),
            ("Quelle propriété répartit les éléments sur l'axe principal d'un conteneur flex ?",
             ["justify-content", "align-items", "flex-direction", "gap"], "justify-content"),
            ("Quel rapport de contraste minimum un texte doit-il atteindre ?",
             ["4.5 pour 1", "2 pour 1", "10 pour 1", "1.5 pour 1"], "4.5 pour 1"),
        ],
    ),
    (
        "b3",
        "JavaScript — les bases",
        "Programmation",
        "Debutant",
        240,
        "Rendre une page interactive : variables et types, conditions et boucles, "
        "fonctions et tableaux, puis manipulation du DOM et gestion des événements. "
        "HTML et CSS sont des prérequis utiles.",
        [
            ("Variables et types", 60, """
<h3>Déclarer une variable</h3>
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
<p><strong>Utilisez toujours <code>===</code></strong>. L'opérateur <code>==</code> applique des conversions implicites surprenantes.</p>
"""),
            ("Conditions et boucles", 60, """
<h3>Les conditions</h3>
<pre><code>if (age >= 18) {
  console.log("majeur");
} else {
  console.log("mineur");
}</code></pre>
<h4>Les valeurs falsy</h4>
<p>Six valeurs sont considérées comme fausses dans une condition : <code>false</code>, <code>0</code>, <code>""</code>, <code>null</code>, <code>undefined</code> et <code>NaN</code>. <strong>Tout le reste est vrai</strong>, y compris le tableau vide <code>[]</code> et l'objet vide <code>{}</code>.</p>
<h3>Les boucles</h3>
<pre><code>for (let i = 0; i &lt; 5; i++) {
  console.log(i);
}

const fruits = ["pomme", "poire"];
for (const fruit of fruits) {
  console.log(fruit);
}</code></pre>
<p><code>for...of</code> parcourt les <em>valeurs</em> et rend le code bien plus lisible qu'une boucle à index quand on n'a pas besoin de la position.</p>
"""),
            ("Fonctions et tableaux", 60, """
<h3>Déclarer une fonction</h3>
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
<p>Ces trois méthodes ne modifient pas le tableau d'origine : elles en renvoient un nouveau.</p>
"""),
            ("Le DOM et les événements", 60, """
<h3>Sélectionner un élément</h3>
<pre><code>const bouton = document.querySelector("#valider");
const cartes = document.querySelectorAll(".carte");</code></pre>
<h3>Modifier la page</h3>
<pre><code>titre.textContent = "Nouveau titre";
bouton.classList.add("actif");
bouton.disabled = true;</code></pre>
<p>Préférez <strong>textContent</strong> à <code>innerHTML</code> : insérer du HTML venant de l'utilisateur ouvre une faille de sécurité appelée <em>injection de script</em>.</p>
<h3>Réagir à une action</h3>
<pre><code>bouton.addEventListener("click", () =&gt; {
  console.log("cliqué");
});</code></pre>
<h4>Empêcher le comportement par défaut</h4>
<pre><code>formulaire.addEventListener("submit", (evenement) =&gt; {
  evenement.preventDefault();
  // traiter les données sans recharger la page
});</code></pre>
"""),
        ],
        [
            ("Quel opérateur compare la valeur et le type ?",
             ["===", "==", "=", "!="], "==="),
            ("Laquelle de ces valeurs est considérée comme vraie dans une condition ?",
             ["Le tableau vide", "La chaîne vide", "Le nombre zéro", "null"], "Le tableau vide"),
            ("Quelle méthode de tableau transforme chaque élément et renvoie un nouveau tableau ?",
             ["map", "filter", "reduce", "push"], "map"),
            ("Pourquoi préférer textContent à innerHTML ?",
             ["Pour éviter une injection de script",
              "Parce que innerHTML n'existe plus",
              "Parce que textContent est plus rapide à écrire",
              "Parce que innerHTML ne fonctionne pas sur mobile"],
             "Pour éviter une injection de script"),
        ],
    ),
    (
        "b4",
        "TypeScript — les bases",
        "Programmation",
        "Intermediaire",
        180,
        "Ajouter un typage statique à JavaScript : types de base et inférence, "
        "interfaces et types littéraux, fonctions typées et génériques, "
        "puis gestion du null et configuration. JavaScript est un prérequis.",
        [
            ("Pourquoi typer et types de base", 45, """
<h3>Le problème que TypeScript résout</h3>
<p>En JavaScript, cette erreur n'apparaît qu'à l'exécution, peut-être en production :</p>
<pre><code>function prix(montant) {
  return montant.toFixed(2);
}
prix("12");   // erreur seulement au moment de l'appel</code></pre>
<p>TypeScript la signale <strong>pendant l'écriture du code</strong>. Il se compile ensuite en JavaScript ordinaire : à l'exécution, les types ont disparu.</p>
<h3>Annoter un type</h3>
<pre><code>let nom: string = "Marie";
let age: number = 30;
let actif: boolean = true;
let notes: number[] = [12, 15, 18];</code></pre>
<h3>L'inférence</h3>
<pre><code>let ville = "Lyon";   // TypeScript déduit string</code></pre>
<p>Inutile d'annoter ce qui est évident. On annote surtout les <strong>paramètres</strong> et les <strong>retours de fonction</strong>, là où l'inférence ne peut rien deviner.</p>
<h4>Le type any</h4>
<p><code>any</code> désactive toute vérification. Il annule l'intérêt de TypeScript : réservez-le aux cas vraiment exceptionnels.</p>
"""),
            ("Interfaces et types littéraux", 45, """
<h3>Décrire la forme d'un objet</h3>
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
<p>C'est l'une des fonctions les plus utiles de TypeScript : l'ensemble des valeurs possibles devient explicite, et l'éditeur les propose automatiquement.</p>
<h3>interface ou type ?</h3>
<p>Les deux se ressemblent. <code>interface</code> convient pour décrire la forme d'un objet et peut être étendue ; <code>type</code> est nécessaire pour les unions et les types calculés.</p>
"""),
            ("Fonctions et génériques", 45, """
<h3>Typer une fonction</h3>
<pre><code>function additionner(a: number, b: number): number {
  return a + b;
}

const saluer = (nom: string): string =&gt; `Bonjour ${nom}`;</code></pre>
<p>Une fonction qui ne renvoie rien a pour type de retour <code>void</code>.</p>
<h3>Les génériques</h3>
<p>Un générique permet d'écrire du code réutilisable sans perdre le type.</p>
<pre><code>function premier&lt;T&gt;(liste: T[]): T | undefined {
  return liste[0];
}

const n = premier([1, 2, 3]);        // number | undefined
const s = premier(["a", "b"]);       // string | undefined</code></pre>
<p><code>T</code> est un paramètre de type : il prend la valeur du type réellement passé. Sans générique, il aurait fallu écrire une fonction par type, ou retomber sur <code>any</code>.</p>
"""),
            ("Null, undefined et configuration", 45, """
<h3>strictNullChecks</h3>
<p>Avec cette option activée, <code>null</code> et <code>undefined</code> ne sont plus acceptés partout : il faut les déclarer explicitement.</p>
<pre><code>function longueur(texte: string | null): number {
  if (texte === null) {
    return 0;
  }
  return texte.length;   // ici TypeScript sait que texte est une string
}</code></pre>
<p>Cette analyse s'appelle le <strong>narrowing</strong> : après le test, le compilateur restreint le type.</p>
<h3>Deux opérateurs pratiques</h3>
<pre><code>const taille = texte?.length;        // undefined si texte est null
const valeur = saisie ?? "defaut";   // defaut seulement si null ou undefined</code></pre>
<p>Attention à la différence avec <code>||</code> : <code>0 || "defaut"</code> donne <code>"defaut"</code> alors que <code>0 ?? "defaut"</code> donne <code>0</code>.</p>
<h3>tsconfig.json</h3>
<p>Ce fichier configure le compilateur. Activez <code>"strict": true</code> dès le départ : l'activer plus tard sur un projet existant demande beaucoup de corrections.</p>
"""),
        ],
        [
            ("Que deviennent les types TypeScript après compilation ?",
             ["Ils disparaissent du JavaScript produit",
              "Ils sont vérifiés à l'exécution",
              "Ils sont convertis en commentaires",
              "Ils sont stockés dans un fichier annexe"],
             "Ils disparaissent du JavaScript produit"),
            ("Quel symbole marque une propriété optionnelle dans une interface ?",
             ["?", "!", "*", "#"], "?"),
            ("Que renvoie l'expression zéro suivi de deux points d'interrogation puis defaut ?",
             ["0", "defaut", "undefined", "null"], "0"),
            ("À quoi sert un générique noté T ?",
             ["À écrire du code réutilisable en conservant le type",
              "À rendre une propriété optionnelle",
              "À désactiver la vérification de type",
              "À déclarer une constante"],
             "À écrire du code réutilisable en conservant le type"),
        ],
    ),
    (
        "b5",
        "Python — les bases",
        "Programmation",
        "Debutant",
        240,
        "Un premier langage accessible : syntaxe et indentation, variables et types, "
        "conditions et boucles, fonctions, puis listes et dictionnaires. "
        "Aucun prérequis en programmation.",
        [
            ("Syntaxe et indentation", 60, """
<h3>L'indentation fait partie du langage</h3>
<p>Là où d'autres langages utilisent des accolades, Python utilise le <strong>décalage du texte</strong> pour délimiter les blocs.</p>
<pre><code>if age &gt;= 18:
    print("majeur")
    print("bienvenue")
print("fin")</code></pre>
<p>Les deux premiers <code>print</code> appartiennent au <code>if</code> parce qu'ils sont indentés. Le troisième s'exécute toujours.</p>
<p>La convention est de <strong>4 espaces</strong>, jamais de tabulations. Une indentation incohérente provoque une <code>IndentationError</code>.</p>
<h3>Afficher et commenter</h3>
<pre><code># ceci est un commentaire
print("Bonjour")
print("Vous avez", 20, "ans")</code></pre>
<h3>Lire une saisie</h3>
<pre><code>nom = input("Votre nom : ")
age = int(input("Votre âge : "))</code></pre>
<p><code>input</code> renvoie toujours du texte : <code>int()</code> est nécessaire pour obtenir un nombre.</p>
"""),
            ("Variables et types", 60, """
<h3>Pas de déclaration de type</h3>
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
<p>Attention : <code>/</code> renvoie toujours un nombre à virgule, même quand le résultat est entier.</p>
"""),
            ("Conditions, boucles et fonctions", 60, """
<h3>Les conditions</h3>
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
<p><code>range(5)</code> s'arrête <strong>avant</strong> 5. <code>range(1, 6)</code> donne 1 à 5.</p>
<h3>Les fonctions</h3>
<pre><code>def additionner(a, b):
    return a + b

def saluer(nom, politesse="Bonjour"):
    return f"{politesse} {nom}"

saluer("Marie")                  # Bonjour Marie
saluer("Marie", "Salut")         # Salut Marie</code></pre>
<p><code>politesse</code> a une valeur par défaut : l'argument devient facultatif.</p>
"""),
            ("Listes et dictionnaires", 60, """
<h3>Les listes</h3>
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
pairs  = [n for n in notes if n % 2 == 0]</code></pre>
"""),
        ],
        [
            ("Comment Python délimite-t-il un bloc de code ?",
             ["Par l'indentation", "Par des accolades", "Par des parenthèses",
              "Par un point-virgule"], "Par l'indentation"),
            ("Que renvoie l'expression range avec l'argument 5 ?",
             ["Les nombres de 0 à 4", "Les nombres de 1 à 5", "Les nombres de 0 à 5",
              "Les nombres de 1 à 4"], "Les nombres de 0 à 4"),
            ("Quel type renvoie toujours la fonction input ?",
             ["str", "int", "float", "bool"], "str"),
            ("Quelle méthode d'un dictionnaire évite une erreur si la clé est absente ?",
             ["get", "keys", "items", "append"], "get"),
        ],
    ),
]
