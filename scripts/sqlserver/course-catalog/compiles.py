# -*- coding: utf-8 -*-
"""Cours de programmation compilee. Partie 3/3 du generateur de seed."""

COMPILES = [
    (
        "c1",
        "C — les bases",
        "Programmation",
        "Intermediaire",
        240,
        "Le langage historique des systèmes : structure d'un programme, types et variables, "
        "conditions et boucles, fonctions, puis pointeurs et tableaux. "
        "Exigeant mais formateur : il montre ce qui se passe réellement en mémoire.",
        [
            ("Premier programme et compilation", 60, """
<h3>Un programme minimal</h3>
<pre><code>#include &lt;stdio.h&gt;

int main(void) {
    printf("Bonjour\\n");
    return 0;
}</code></pre>
<ul>
  <li><code>#include</code> charge une bibliothèque ; <code>stdio.h</code> fournit l'affichage</li>
  <li><code>main</code> est le point d'entrée : l'exécution commence toujours là</li>
  <li><code>return 0</code> signale au système que tout s'est bien passé</li>
  <li><code>\\n</code> est un saut de ligne</li>
</ul>
<h3>Compiler</h3>
<pre><code>gcc programme.c -o programme
./programme</code></pre>
<p>Contrairement à Python ou JavaScript, le C est <strong>compilé</strong> : le code source est traduit en instructions machine avant d'être exécuté. Les erreurs de syntaxe sont donc détectées avant le lancement.</p>
<p>Activez systématiquement les avertissements : <code>gcc -Wall -Wextra</code>. Ils révèlent quantité de bugs silencieux.</p>
"""),
            ("Types et variables", 60, """
<h3>Déclarer avec un type</h3>
<pre><code>int age = 30;
float taille = 1.68f;
double precis = 3.14159;
char lettre = 'A';</code></pre>
<p>En C, le type est <strong>obligatoire</strong> et ne change jamais.</p>
<h3>Il n'y a pas de booléen natif</h3>
<p>Historiquement, le C utilise des entiers : <strong>0 est faux</strong>, toute autre valeur est vraie. Depuis C99, <code>#include &lt;stdbool.h&gt;</code> fournit <code>bool</code>, <code>true</code> et <code>false</code>.</p>
<h3>Afficher avec printf</h3>
<pre><code>printf("Age : %d\\n", age);
printf("Taille : %.2f\\n", taille);
printf("Lettre : %c\\n", lettre);
printf("Texte : %s\\n", "bonjour");</code></pre>
<p><strong>Le format doit correspondre au type.</strong> Utiliser <code>%d</code> pour un <code>double</code> produit un résultat incohérent, sans que le programme ne plante forcément : c'est une source de bugs difficiles.</p>
<h3>Taille et dépassement</h3>
<p>Un <code>int</code> occupe généralement 4 octets, soit environ ±2 milliards. Dépasser cette limite ne provoque pas d'erreur : la valeur « boucle » silencieusement.</p>
"""),
            ("Conditions, boucles et fonctions", 60, """
<h3>Conditions</h3>
<pre><code>if (age &gt;= 18) {
    printf("majeur\\n");
} else {
    printf("mineur\\n");
}</code></pre>
<h4>Le piège du simple égal</h4>
<pre><code>if (x = 5)   // affecte 5 à x puis teste 5 : toujours vrai
if (x == 5)  // compare</code></pre>
<p>Cette confusion compile sans erreur. C'est l'un des bugs les plus coûteux de l'histoire du C.</p>
<h3>Boucles</h3>
<pre><code>for (int i = 0; i &lt; 5; i++) {
    printf("%d\\n", i);
}

while (reste &gt; 0) {
    reste--;
}</code></pre>
<h3>Fonctions</h3>
<pre><code>int additionner(int a, int b) {
    return a + b;
}</code></pre>
<p>Le type de retour précède le nom. Une fonction qui ne renvoie rien a le type <code>void</code>. Elle doit être déclarée <strong>avant</strong> son utilisation, d'où les prototypes placés en tête de fichier.</p>
"""),
            ("Pointeurs et tableaux", 60, """
<h3>Une variable a une adresse</h3>
<pre><code>int age = 30;
int *pointeur = &amp;age;    // adresse de age

printf("%d\\n", age);       // 30
printf("%d\\n", *pointeur); // 30  valeur à cette adresse</code></pre>
<ul>
  <li><code>&amp;</code> donne l'<strong>adresse</strong> d'une variable</li>
  <li><code>*</code> donne la <strong>valeur</strong> stockée à une adresse</li>
</ul>
<h3>À quoi ça sert</h3>
<p>Sans pointeur, une fonction reçoit une copie et ne peut pas modifier la variable d'origine :</p>
<pre><code>void doubler(int *n) {
    *n = *n * 2;
}

int valeur = 5;
doubler(&amp;valeur);   // valeur vaut maintenant 10</code></pre>
<h3>Tableaux et chaînes</h3>
<pre><code>int notes[3] = {12, 15, 18};
char nom[] = "Marie";</code></pre>
<p>Le nom d'un tableau est l'adresse de son premier élément. Une chaîne est un tableau de caractères terminé par le caractère nul <code>\\0</code>.</p>
<p><strong>Aucune vérification des bornes.</strong> Écrire dans <code>notes[10]</code> compile et s'exécute, en corrompant la mémoire voisine. C'est la cause historique de nombreuses failles de sécurité.</p>
"""),
        ],
        [
            ("Quel opérateur donne l'adresse d'une variable en C ?",
             ["&", "*", "#", "@"], "&"),
            ("Que vaut la condition écrite avec un simple signe égal entre x et 5 ?",
             ["Elle affecte puis est toujours vraie",
              "Elle compare correctement",
              "Elle provoque une erreur de compilation",
              "Elle est toujours fausse"],
             "Elle affecte puis est toujours vraie"),
            ("Quelle valeur est considérée comme fausse en C ?",
             ["0", "1", "-1", "Toute valeur négative"], "0"),
            ("Que se passe-t-il si on écrit au-delà de la fin d'un tableau ?",
             ["La mémoire voisine est corrompue sans erreur",
              "Le compilateur refuse de compiler",
              "Le tableau s'agrandit automatiquement",
              "Une exception est levée"],
             "La mémoire voisine est corrompue sans erreur"),
        ],
    ),
    (
        "c2",
        "C++ — les bases",
        "Programmation",
        "Intermediaire",
        240,
        "Du C vers la programmation objet : entrées-sorties et références, classes et "
        "encapsulation, constructeurs et gestion de la mémoire, puis la bibliothèque standard. "
        "Des notions de C aident mais ne sont pas indispensables.",
        [
            ("Premier programme et références", 60, """
<h3>Entrées et sorties</h3>
<pre><code>#include &lt;iostream&gt;

int main() {
    std::cout &lt;&lt; "Bonjour" &lt;&lt; std::endl;

    int age;
    std::cin &gt;&gt; age;
    return 0;
}</code></pre>
<p><code>std::</code> indique l'espace de noms standard. En petit programme, <code>using namespace std;</code> l'évite, mais c'est déconseillé dans un fichier d'en-tête car cela provoque des collisions de noms.</p>
<h3>Les références</h3>
<pre><code>void doubler(int &amp;n) {
    n = n * 2;
}

int valeur = 5;
doubler(valeur);   // vaut 10 : pas besoin de &amp; à l'appel</code></pre>
<p>Une <strong>référence</strong> est un alias vers une variable existante. Plus sûre qu'un pointeur : elle ne peut pas être nulle ni être réassignée.</p>
<h3>Passer un gros objet sans le copier</h3>
<pre><code>void afficher(const std::string &amp;texte);</code></pre>
<p><code>const</code> garantit que la fonction ne modifiera pas l'objet, et <code>&amp;</code> évite une copie coûteuse. C'est la signature idiomatique en C++.</p>
"""),
            ("Classes et encapsulation", 60, """
<h3>Définir une classe</h3>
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
  <li><strong>private</strong> — accessible uniquement depuis la classe. C'est le défaut pour <code>class</code>.</li>
  <li><strong>public</strong> — accessible de l'extérieur</li>
  <li><strong>protected</strong> — accessible aussi aux classes dérivées</li>
</ul>
<p>Garder les données en <code>private</code> est l'<strong>encapsulation</strong> : l'état ne peut être modifié que par des méthodes qui en contrôlent la validité. Ici, impossible de déposer un montant négatif.</p>
<h3>Le mot-clé const sur une méthode</h3>
<p><code>double getSolde() const</code> promet que la méthode ne modifie pas l'objet. Le compilateur le vérifie, et cela permet d'appeler la méthode sur un objet constant.</p>
"""),
            ("Constructeurs et mémoire", 60, """
<h3>Le constructeur</h3>
<pre><code>class Point {
    int x, y;
public:
    Point(int abscisse, int ordonnee) : x(abscisse), y(ordonnee) {}
};

Point p(3, 4);</code></pre>
<p>La partie après les deux-points est la <strong>liste d'initialisation</strong>. Elle construit directement les membres, plus efficacement qu'une affectation dans le corps.</p>
<h3>Pile et tas</h3>
<pre><code>Point a(1, 2);                 // sur la pile : détruit automatiquement
Point *b = new Point(3, 4);    // sur le tas : à libérer soi-même
delete b;</code></pre>
<p>Oublier le <code>delete</code> provoque une <strong>fuite de mémoire</strong>.</p>
<h3>La solution moderne</h3>
<pre><code>#include &lt;memory&gt;

auto c = std::make_unique&lt;Point&gt;(5, 6);
// libéré automatiquement en fin de portée</code></pre>
<p>Les <strong>pointeurs intelligents</strong> libèrent la mémoire tout seuls. En C++ moderne, on évite <code>new</code> et <code>delete</code> écrits à la main.</p>
"""),
            ("La bibliothèque standard", 60, """
<h3>string</h3>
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
<p>Un <code>vector</code> est un tableau de taille variable. C'est le conteneur à utiliser par défaut.</p>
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
<p>Une seule fonction fonctionne pour tous les types comparables, sans perte de performance : le compilateur génère une version par type utilisé.</p>
"""),
        ],
        [
            ("Quel avantage une référence a-t-elle sur un pointeur ?",
             ["Elle ne peut pas être nulle", "Elle occupe moins de mémoire",
              "Elle est plus rapide à écrire", "Elle peut être réassignée"],
             "Elle ne peut pas être nulle"),
            ("Quelle est la visibilité par défaut des membres d'une classe en C++ ?",
             ["private", "public", "protected", "internal"], "private"),
            ("Que se passe-t-il si on oublie delete après un new ?",
             ["Une fuite de mémoire", "Une erreur de compilation",
              "Le programme s'arrête", "La mémoire est libérée automatiquement"],
             "Une fuite de mémoire"),
            ("Quel conteneur standard représente un tableau de taille variable ?",
             ["vector", "map", "string", "array"], "vector"),
        ],
    ),
    (
        "c3",
        "C# — les bases",
        "Programmation",
        "Debutant",
        240,
        "Le langage principal de la plateforme .NET : syntaxe et types, classes et propriétés, "
        "collections et LINQ, puis gestion des erreurs et asynchrone. "
        "Accessible à un débutant motivé.",
        [
            ("Premier programme et types", 60, """
<h3>Un programme minimal</h3>
<pre><code>Console.WriteLine("Bonjour");</code></pre>
<p>Depuis .NET 6, les <em>top-level statements</em> permettent d'écrire directement le code. La forme complète reste utile à connaître :</p>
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
<p><strong>Utilisez <code>decimal</code> pour l'argent</strong> : <code>double</code> introduit des erreurs d'arrondi inacceptables en comptabilité.</p>
<h3>var et interpolation</h3>
<pre><code>var ville = "Lyon";                       // le type reste string
Console.WriteLine($"Bonjour {nom}");      // interpolation</code></pre>
<p><code>var</code> ne rend pas le type dynamique : il est déduit à la compilation et ne change plus.</p>
"""),
            ("Classes et propriétés", 60, """
<h3>Une classe</h3>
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
<p>Le point d'interrogation indique qu'une référence peut être nulle. Activé par défaut dans les projets récents, ce mécanisme évite beaucoup de <code>NullReferenceException</code>.</p>
"""),
            ("Collections et LINQ", 60, """
<h3>Les collections</h3>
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
<p>Une requête LINQ ne s'exécute pas à l'écriture mais au moment du parcours, par exemple lors de l'appel à <code>ToList()</code>. Sur une base de données via Entity Framework, c'est ce qui permet de traduire la requête en SQL et de ne ramener que les lignes utiles.</p>
<p>Préférez <code>FirstOrDefault</code> à <code>First</code> quand l'absence de résultat est possible : <code>First</code> lève une exception.</p>
"""),
            ("Erreurs et asynchrone", 60, """
<h3>Gérer les exceptions</h3>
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
<p>Pendant l'attente, le thread sert d'autres requêtes. C'est ce qui permet à une API de tenir la charge sans multiplier les threads.</p>
<p><strong>Ne jamais écrire</strong> <code>.Result</code> ou <code>.Wait()</code> sur une tâche : cela peut bloquer définitivement l'application.</p>
"""),
        ],
        [
            ("Quel type utiliser pour représenter un montant monétaire ?",
             ["decimal", "double", "float", "int"], "decimal"),
            ("Que signifie le point d'interrogation après un type comme string ?",
             ["La référence peut être nulle", "Le type est générique",
              "La valeur est optionnelle à la construction", "Le type est dynamique"],
             "La référence peut être nulle"),
            ("Quand une requête LINQ s'exécute-t-elle ?",
             ["Au moment du parcours", "Dès son écriture", "À la compilation",
              "À la fermeture du programme"], "Au moment du parcours"),
            ("Que renvoie FirstOrDefault si aucun élément ne correspond ?",
             ["La valeur par défaut du type", "Une exception", "null uniquement",
              "Le premier élément"], "La valeur par défaut du type"),
        ],
    ),
    (
        "c4",
        "VB.NET — les bases",
        "Programmation",
        "Debutant",
        180,
        "Visual Basic .NET : syntaxe verbeuse et lisible, types et variables, "
        "structures de contrôle, procédures et fonctions, puis classes et collections. "
        "Un bon premier langage, très utilisé en gestion et dans les applications métier.",
        [
            ("Syntaxe et premier programme", 45, """
<h3>Un programme minimal</h3>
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
<pre><code>' ceci est un commentaire</code></pre>
<h3>Une option à activer</h3>
<pre><code>Option Strict On</code></pre>
<p>Sans elle, VB.NET effectue des conversions implicites qui masquent des erreurs. <strong>Activez-la toujours</strong> : vous obtenez une vérification de type comparable à celle de C#.</p>
<p>VB.NET et C# produisent le même code intermédiaire et accèdent aux mêmes bibliothèques .NET. Le choix entre les deux est surtout une affaire de goût et d'historique d'entreprise.</p>
"""),
            ("Variables et opérateurs", 45, """
<h3>Déclarer</h3>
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
  <li><code>\\</code> — division entière</li>
  <li><code>Mod</code> — reste</li>
  <li><code>^</code> — puissance</li>
</ul>
<pre><code>Dim message As String = "Bonjour " &amp; nom
Dim reste As Integer = 7 Mod 2        ' 1</code></pre>
<p>Utilisez <code>&amp;</code> et non <code>+</code> pour assembler du texte : <code>+</code> peut tenter une addition numérique.</p>
<h3>Comparer et combiner</h3>
<p>VB.NET écrit les opérateurs logiques en toutes lettres : <code>And</code>, <code>Or</code>, <code>Not</code>. Préférez <code>AndAlso</code> et <code>OrElse</code>, qui n'évaluent la seconde condition que si nécessaire.</p>
"""),
            ("Conditions et boucles", 45, """
<h3>If</h3>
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
<p>Plus lisible qu'une longue suite de <code>ElseIf</code>, et <code>Case 14 To 15</code> exprime directement un intervalle.</p>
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
<p>Attention : <code>For i = 1 To 5</code> inclut la valeur 5, contrairement aux boucles à index de C# ou Java.</p>
"""),
            ("Procédures, classes et collections", 45, """
<h3>Sub et Function</h3>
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
<p><code>New</code> est le constructeur et <code>Me</code> désigne l'instance courante (l'équivalent de <code>this</code>).</p>
<h3>Collections</h3>
<pre><code>Dim notes As New List(Of Integer) From {12, 15, 18}
notes.Add(20)

Dim bonnes = notes.Where(Function(n) n &gt;= 15).ToList()</code></pre>
<p>LINQ fonctionne aussi en VB.NET : les fonctions anonymes s'écrivent avec <code>Function(...)</code>.</p>
"""),
        ],
        [
            ("Quel opérateur assemble deux chaînes en VB.NET ?",
             ["&", "+", ".", "||"], "&"),
            ("Que fait l'instruction Option Strict On ?",
             ["Elle interdit les conversions implicites",
              "Elle rend la casse significative",
              "Elle active les commentaires",
              "Elle accélère la compilation"],
             "Elle interdit les conversions implicites"),
            ("La boucle For i de 1 To 5 inclut-elle la valeur 5 ?",
             ["Oui", "Non", "Seulement avec Step", "Seulement si i est Integer"], "Oui"),
            ("Quelle est la différence entre Sub et Function ?",
             ["Function renvoie une valeur", "Sub renvoie une valeur",
              "Sub est plus rapide", "Function ne prend pas de paramètres"],
             "Function renvoie une valeur"),
        ],
    ),
    (
        "c5",
        "Java — les bases",
        "Programmation",
        "Debutant",
        240,
        "Un langage objet très répandu en entreprise : structure d'une classe, types et variables, "
        "contrôle de flux, programmation objet, puis collections et exceptions. "
        "Accessible sans expérience préalable.",
        [
            ("Premier programme et compilation", 60, """
<h3>Tout vit dans une classe</h3>
<pre><code>public class Bonjour {
    public static void main(String[] args) {
        System.out.println("Bonjour");
    }
}</code></pre>
<p>En Java, il n'existe pas de code hors d'une classe. Le fichier doit porter le <strong>même nom que la classe publique</strong> : ici <code>Bonjour.java</code>.</p>
<h3>Compiler et exécuter</h3>
<pre><code>javac Bonjour.java
java Bonjour</code></pre>
<p>Java se compile en <em>bytecode</em>, exécuté ensuite par la machine virtuelle (JVM). C'est ce qui permet au même programme compilé de tourner sur Windows, Linux ou macOS.</p>
<h3>Décomposer la signature de main</h3>
<ul>
  <li><code>public</code> — accessible de partout</li>
  <li><code>static</code> — appelable sans créer d'objet</li>
  <li><code>void</code> — ne renvoie rien</li>
  <li><code>String[] args</code> — les arguments de la ligne de commande</li>
</ul>
"""),
            ("Types et variables", 60, """
<h3>Types primitifs</h3>
<pre><code>int age = 30;
double taille = 1.68;
boolean actif = true;
char lettre = 'A';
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
<p><strong>Utilisez toujours <code>equals</code></strong> pour comparer des objets. <code>==</code> ne teste que l'identité des références.</p>
<h3>Conversion</h3>
<pre><code>int entier = (int) 3.9;                    // 3  troncature
int nombre = Integer.parseInt("42");
String texte = String.valueOf(42);</code></pre>
<p>La conversion d'un <code>double</code> vers <code>int</code> tronque sans arrondir : 3.9 devient 3.</p>
"""),
            ("Contrôle de flux", 60, """
<h3>Conditions</h3>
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
<p>La forme avec flèche, introduite récemment, évite l'oubli du <code>break</code> de l'ancienne syntaxe — une source classique de bugs.</p>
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
<p>La boucle <code>for each</code> est préférable dès qu'on n'a pas besoin de l'indice : plus lisible et sans risque de dépassement.</p>
"""),
            ("Objets, collections et exceptions", 60, """
<h3>Une classe</h3>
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
<p>Les champs sont <code>private</code> et l'accès passe par des méthodes : c'est l'encapsulation. <code>this</code> distingue le champ du paramètre de même nom.</p>
<h3>Collections</h3>
<pre><code>List&lt;String&gt; noms = new ArrayList&lt;&gt;();
noms.add("Marie");

Map&lt;String, Integer&gt; ages = new HashMap&lt;&gt;();
ages.put("Marie", 30);</code></pre>
<p>On déclare par l'<strong>interface</strong> (<code>List</code>, <code>Map</code>) et on instancie une implémentation : changer <code>ArrayList</code> pour <code>LinkedList</code> ne casse alors rien.</p>
<h3>Exceptions</h3>
<pre><code>try {
    int resultat = 10 / diviseur;
} catch (ArithmeticException e) {
    System.out.println("Division par zéro");
} finally {
    System.out.println("Terminé");
}</code></pre>
<p>Java distingue les exceptions <strong>vérifiées</strong>, que le compilateur oblige à traiter ou à déclarer, des exceptions non vérifiées comme <code>NullPointerException</code>.</p>
"""),
        ],
        [
            ("Comment compare-t-on le contenu de deux chaînes en Java ?",
             ["Avec equals", "Avec ==", "Avec compare", "Avec ="], "Avec equals"),
            ("Que doit contenir le nom du fichier source d'une classe publique ?",
             ["Le même nom que la classe", "Le nom du package",
              "Le nom de la méthode main", "N'importe quel nom"],
             "Le même nom que la classe"),
            ("Que vaut la conversion de 3.9 vers un int ?",
             ["3", "4", "3.9", "Une erreur"], "3"),
            ("Pourquoi déclarer une variable par l'interface List plutôt que par ArrayList ?",
             ["Pour pouvoir changer d'implémentation",
              "Parce que ArrayList est obsolète",
              "Pour améliorer les performances",
              "Parce que c'est obligatoire"],
             "Pour pouvoir changer d'implémentation"),
        ],
    ),
]
