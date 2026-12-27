```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# Remerciements

Je tiens à remercier toutes les personnes qui m'ont accompagné et soutenu dans la réalisation de ce projet.

J'adresse mes sincères remerciements à mon encadrant pour ses conseils, sa disponibilité et les orientations qui m'ont permis de progresser tout au long de ce travail.

Je remercie également les membres du jury pour l'intérêt qu'ils portent à ce projet et pour le temps consacré à son évaluation.

Enfin, je remercie ma famille, mes amis et toutes les personnes qui m'ont encouragé durant mon parcours. Leur soutien m'a aidé à mener ce projet à son terme.

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# Table des matières

1. [Introduction générale](#introduction-générale)
2. [Contexte et problématique](#contexte-et-problématique)
3. [Présentation et objectifs du projet](#présentation-et-objectifs-du-projet)
4. [Fonctionnalités et valeur ajoutée pour les élèves](#fonctionnalités-et-valeur-ajoutée-pour-les-élèves)
5. [Architecture de la solution](#architecture-de-la-solution)
6. [Langages et technologies utilisés](#langages-et-technologies-utilisés)
7. [Qualité, sécurité et limites](#qualité-sécurité-et-limites)
8. [Conclusion et perspectives](#conclusion-et-perspectives)
9. [Références du projet](#références-du-projet)

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# 1. Introduction générale {#introduction-générale}

La transformation numérique a modifié les façons d'enseigner et d'apprendre. Aujourd'hui, un élève peut consulter des ressources pédagogiques à distance, suivre des vidéos et évaluer ses connaissances sans être limité à une salle de classe. Cependant, la disponibilité de contenus en ligne ne suffit pas à garantir une expérience d'apprentissage organisée et adaptée à chaque personne. Les ressources peuvent être dispersées, la progression difficile à suivre et l'accompagnement insuffisant lorsque l'apprenant travaille seul.

C'est dans ce contexte qu'a été développé **EduPlatform**, une plateforme éducative accessible depuis une interface web et une application mobile. Le projet cherche à réunir, dans un même environnement, les principales étapes d'un parcours de formation : découverte des cours, inscription, consultation des contenus, suivi de la progression et évaluation des acquis. Il propose également des outils destinés aux instructeurs et aux administrateurs, afin de faciliter la gestion et la supervision des formations.

Pour enrichir l'expérience de l'élève, EduPlatform intègre notamment un assistant conversationnel, des recommandations de cours, des questionnaires à choix multiples et des notifications. Le suivi des modules permet de reprendre une formation déjà commencée, tandis que les évaluations donnent à l'apprenant une indication de ses résultats. Ces fonctionnalités visent à encourager l'autonomie et à rendre le parcours plus lisible. L'assistant reste une aide complémentaire : ses réponses doivent être vérifiées et ne remplacent pas l'enseignant.

Sur le plan technique, la solution s'appuie sur une API développée avec ASP.NET Core, une interface web Blazor et un client mobile Flutter. Les données relationnelles, les événements d'activité et certains mécanismes de cache sont pris en charge par des technologies adaptées à leurs rôles respectifs. L'ensemble constitue une base pour expérimenter les apports du traitement des données et de l'intelligence artificielle dans un contexte éducatif.

Ce rapport présente d'abord la problématique et les objectifs du projet, puis décrit les fonctionnalités proposées et leur intérêt pour les élèves. Il explique ensuite l'architecture et les principales technologies utilisées, avant d'aborder les limites actuelles et les perspectives d'amélioration.

```{=openxml}
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```

# 2. Contexte et problématique {#contexte-et-problématique}

## 2.1. Contexte

L'apprentissage à distance offre davantage de souplesse : les étudiants peuvent accéder aux contenus selon leurs disponibilités et revenir sur une notion autant de fois que nécessaire. Les enseignants peuvent, de leur côté, diffuser des supports et suivre l'activité de leurs apprenants. Cette souplesse suppose néanmoins que les outils restent faciles à utiliser et que les différentes étapes de la formation soient cohérentes.

Dans un parcours composé de plusieurs outils indépendants, un élève peut devoir chercher les cours sur un site, regarder les vidéos ailleurs, répondre à un questionnaire sur un autre service et conserver lui-même une trace de son avancement. La multiplication des espaces et des manipulations peut rendre le suivi moins clair.

## 2.2. Problème identifié

Le problème traité est le suivant : **comment proposer un environnement d'apprentissage numérique qui centralise les contenus, accompagne l'élève dans sa progression et aide les enseignants à gérer leurs formations ?**

Cette problématique se décline en plusieurs besoins :

- faciliter la recherche et la consultation des cours ;
- permettre à chaque élève de retrouver son avancement ;
- proposer un moyen de vérifier les connaissances acquises ;
- fournir une aide complémentaire lorsque l'élève rencontre une difficulté ;
- donner aux instructeurs des outils pour créer et suivre leurs cours ;
- permettre aux administrateurs de superviser les contenus et les utilisateurs.

## 2.3. Objectifs

L'objectif général est de concevoir une plateforme d'apprentissage réunissant ces besoins. Les objectifs spécifiques sont de simplifier l'accès aux formations, de rendre la progression visible, de proposer des évaluations et de faciliter la gestion pédagogique. L'utilisation du web et du mobile vise à rendre la plateforme accessible depuis différents appareils, sous réserve d'une connexion et d'un déploiement adaptés.

# 3. Présentation et objectifs du projet {#présentation-et-objectifs-du-projet}

EduPlatform est une application de formation en ligne organisée autour de trois types d'utilisateurs :

- **L'élève ou apprenant** crée son compte, découvre les cours, s'inscrit, consulte les modules et suit sa progression.
- **L'instructeur** prépare les cours et leurs contenus, gère les modules et les questions, puis consulte les informations relatives aux apprenants et aux évaluations.
- **L'administrateur** supervise les comptes et les rôles, examine les cours soumis à validation et intervient sur la modération et l'administration de la plateforme.

La plateforme associe une interface web et une application mobile à une même API. Cette séparation permet aux clients de communiquer avec les services métier par des échanges HTTP. Les données nécessaires aux comptes, aux cours et aux inscriptions sont conservées dans une base relationnelle ; d'autres composants contribuent au suivi des activités, au cache et au traitement d'événements.

L'ambition du projet n'est pas uniquement de publier des cours. Elle est aussi de réunir des outils qui soutiennent le parcours de l'apprenant, de la découverte d'une formation jusqu'à l'évaluation de ses acquis.

# 4. Fonctionnalités et valeur ajoutée pour les élèves {#fonctionnalités-et-valeur-ajoutée-pour-les-élèves}

## 4.1. Découvrir des formations

Le catalogue présente les cours publiés. La recherche, les catégories et les filtres aident l'élève à repérer une formation correspondant à ses besoins. Une fiche de cours présente notamment ses informations, son programme et les avis disponibles. L'élève peut ainsi examiner le contenu avant de s'engager.

**Apport :** réduire le temps consacré à la recherche et faciliter le choix d'un cours.

## 4.2. Apprendre à son rythme

Les cours sont organisés en modules et peuvent inclure des textes, des vidéos, des sous-titres et des ressources téléchargeables selon le contenu fourni par l'instructeur. La plateforme conserve la progression par module et permet de reprendre la lecture d'une vidéo. L'apprenant peut ainsi répartir son travail dans le temps.

**Apport :** offrir un parcours plus souple et éviter de perdre le fil après une interruption.

## 4.3. Vérifier ses connaissances

Des questionnaires à choix multiples permettent d'évaluer les connaissances sur un cours. L'élève reçoit un résultat après soumission et peut effectuer une nouvelle tentative. Un certificat est consultable pour les parcours remplissant les conditions prévues par la plateforme ; une version PDF et un lien de vérification sont également prévus dans les fonctionnalités du projet.

**Apport :** permettre à l'élève de faire le point sur ses acquis et de valoriser une réussite. Un certificat de plateforme ne doit toutefois pas être présenté comme un diplôme officiel sans reconnaissance appropriée.

## 4.4. Bénéficier d'une aide complémentaire

Un assistant conversationnel permet de poser des questions dans le contexte d'un cours. Il utilise un service d'intelligence artificielle externe lorsque celui-ci est correctement configuré. Ses réponses peuvent aider à reformuler une notion ou à orienter une recherche, mais elles peuvent aussi contenir des erreurs.

**Apport :** disposer d'une aide supplémentaire pendant l'apprentissage, sans remplacer le jugement de l'élève ni l'accompagnement de l'enseignant.

## 4.5. Recevoir des suggestions et rester informé

Le projet comprend un système de recommandations fondé sur les inscriptions et un système de notifications. Les recommandations peuvent aider à découvrir d'autres formations ; leur pertinence dépend notamment des données disponibles et de l'entraînement du modèle. En l'absence de modèle entraîné, une sélection de cours disponibles peut être proposée sans personnalisation.

**Apport :** orienter la découverte de nouveaux contenus et rendre certains événements de la plateforme plus visibles.

## 4.6. Donner son avis et accéder à plusieurs supports

Les apprenants inscrits peuvent noter un cours, laisser un commentaire et signaler un avis. Les utilisateurs disposent d'une interface web et d'un client mobile, ce qui facilite l'accès depuis différents appareils. Le paiement des cours payants n'est toutefois pas réalisé dans l'application mobile ; le paiement réel dépend d'une configuration externe et de validations supplémentaires.

**Apport :** aider les futurs élèves dans leur choix et permettre un accès plus flexible, tout en conservant une modération des avis.

Ces bénéfices décrivent les usages recherchés par la solution. Leur effet réel sur la réussite scolaire, l'engagement ou le temps d'apprentissage reste à mesurer auprès d'utilisateurs.

# 5. Architecture de la solution {#architecture-de-la-solution}

## 5.1. Vue d'ensemble

L'architecture sépare la présentation, les traitements métier et l'accès aux données :

1. **Clients web et mobile :** ils affichent les pages et transmettent les actions des utilisateurs.
2. **API ASP.NET Core :** elle reçoit les requêtes, applique les règles d'accès et coordonne les traitements.
3. **Domaine et données :** les modèles métier et les composants d'accès aux bases organisent les informations de la plateforme.
4. **Services complémentaires :** cache, événements, recommandations et service d'IA complètent les fonctionnalités principales.

Un parcours typique commence par une action dans le navigateur ou l'application mobile. Le client envoie une requête à l'API ; celle-ci vérifie les droits, effectue les opérations nécessaires sur les données, puis renvoie une réponse que le client affiche.

## 5.2. Organisation du projet

| Partie | Responsabilité principale |
|---|---|
| EduPlatform.Web | Interface web et composants Blazor |
| Application mobile Flutter | Interface mobile pour les différents rôles |
| EduPlatform.API | API, contrôleurs et services applicatifs |
| EduPlatform.Core | Modèles et logique métier partagée |
| EduPlatform.Data | Accès aux données relationnelles, Cassandra et Redis |
| EduPlatform.BigData | Événements Kafka, analyse et recommandations |
| EduPlatform.Tests | Tests automatisés de différentes parties de l'application |

Cette organisation facilite la compréhension des responsabilités, même si les différents services restent dépendants de leur configuration et de leur environnement d'exécution.

## 5.3. Exemple de parcours

Un élève crée un compte, consulte le catalogue et s'inscrit à un cours gratuit. Il ouvre un module et regarde une vidéo ; sa progression est enregistrée pour une consultation ultérieure. Après avoir étudié le contenu, il répond au QCM. Il peut ensuite consulter son résultat, donner un avis et, lorsque les conditions sont remplies, accéder à un certificat.

# 6. Langages et technologies utilisés {#langages-et-technologies-utilisés}

## 6.1. Langages

### C#

C# est un langage de programmation développé par Microsoft. Il permet d'écrire des applications structurées à l'aide de classes, de types et de mécanismes asynchrones. Dans EduPlatform, il est utilisé pour l'API, la logique métier, l'accès aux données, les tests et une partie de l'interface web Blazor.

### Dart

Dart est le langage utilisé par Flutter. Il sert à développer l'application mobile du projet, notamment ses écrans, la navigation et la communication avec l'API. Son utilisation avec Flutter permet de partager une grande partie du code entre les versions mobiles ciblées.

### HTML et Razor

HTML décrit la structure d'une page web : titres, textes, formulaires, liens et autres éléments. Razor est une syntaxe qui associe du balisage HTML à du code C# pour construire des composants dynamiques. Dans EduPlatform, les pages et composants Blazor utilisent notamment Razor pour afficher les cours et les espaces utilisateurs.

### CSS

CSS définit l'apparence des pages : couleurs, tailles, disposition et adaptation aux écrans. Dans le projet, les feuilles de style contribuent à la présentation de l'interface web et à son utilisation sur différentes tailles d'écran.

### JavaScript

JavaScript est un langage exécuté dans le navigateur. EduPlatform l'utilise pour certains comportements côté client, notamment autour de la session et de la lecture vidéo, en complément des composants Blazor.

### SQL et CQL

SQL sert à interroger et à organiser les données relationnelles. L'application utilise principalement Entity Framework Core pour travailler avec ces données et comprend également des scripts SQL. CQL est le langage de requête de Cassandra ; il sert à définir et manipuler les données stockées dans cette base.

### Autres formats et scripts

JSON structure les données échangées par l'API et certaines configurations. YAML décrit notamment la composition des services Docker et la configuration de l'application Flutter. Des scripts PowerShell et shell automatisent certaines opérations de développement et de déploiement. Ces outils accompagnent le projet sans constituer ses principaux langages applicatifs.

## 6.2. Frameworks et outils applicatifs

### .NET et ASP.NET Core

.NET est une plateforme de développement permettant d'exécuter des applications C# ; les projets principaux du dépôt ciblent .NET 10. ASP.NET Core est le framework utilisé pour construire l'API HTTP. Celle-ci expose des opérations pour les comptes, les cours, la progression, les évaluations et les autres services de la plateforme.

### Blazor

Blazor est un framework .NET pour construire des interfaces web interactives avec C# et Razor. Dans EduPlatform, il est utilisé pour l'interface web et ses espaces destinés aux apprenants, aux instructeurs et aux administrateurs.

### Flutter

Flutter est un framework de création d'interfaces multiplateformes. Le client mobile du projet utilise Flutter et Dart pour communiquer avec l'API et présenter les fonctionnalités adaptées aux trois rôles. La publication sur les appareils et les boutiques reste soumise aux étapes de compilation, de signature et de validation propres à chaque plateforme.

### Entity Framework Core

Entity Framework Core est un outil d'accès aux données relationnelles pour .NET. Il relie les objets C# aux tables et facilite les requêtes et les migrations de schéma. Dans le projet, il intervient notamment pour les données des utilisateurs, des cours et des inscriptions.

### API REST et Swagger/OpenAPI

Une API REST expose des ressources et des opérations par HTTP afin que plusieurs clients puissent utiliser les mêmes services. EduPlatform s'en sert pour relier le web et le mobile au serveur. OpenAPI décrit les opérations de l'API et Swagger fournit une interface de consultation et d'essai destinée aux développeurs.

### SignalR

SignalR permet d'établir des échanges en temps réel entre le serveur et les clients. Dans EduPlatform, il contribue à la diffusion des notifications sans exiger que l'utilisateur recharge systématiquement la page.

## 6.3. Stockage, données et intelligence artificielle

### PostgreSQL et SQL Server

PostgreSQL et SQL Server sont des systèmes de gestion de bases de données relationnelles. Ils organisent les informations en tables reliées entre elles. Le projet prend en charge les deux fournisseurs : la configuration Docker actuelle utilise PostgreSQL par défaut, tandis que SQL Server reste disponible dans un profil spécifique et pour les scénarios de retour arrière.

### Apache Cassandra

Cassandra est une base de données NoSQL conçue pour la distribution des données. Dans EduPlatform, elle est utilisée pour certaines données d'activité, de résultats et d'historique de conversation. Elle complète la base relationnelle plutôt que de la remplacer pour l'ensemble des données.

### Redis

Redis est un système de stockage en mémoire souvent utilisé comme cache. La plateforme l'emploie pour conserver temporairement certaines données fréquemment demandées, afin de limiter des lectures répétées. Son intérêt dépend de la configuration et de l'utilisation effective de l'application.

### Apache Kafka et ZooKeeper

Kafka est une plateforme de diffusion d'événements. Elle permet de publier des messages liés aux activités afin que des composants puissent les traiter séparément. Dans la configuration Docker du projet, ZooKeeper participe à la coordination de l'instance Kafka utilisée. La présence de Kafka ne signifie pas que toutes les analyses pédagogiques sont automatisées.

### ML.NET

ML.NET est une bibliothèque d'apprentissage automatique pour .NET. Le projet l'utilise dans un service de recommandation qui peut entraîner un modèle à partir des inscriptions et classer des cours disponibles. La qualité des suggestions dépend des données et doit être évaluée ; sans modèle entraîné, une liste de cours disponibles est renvoyée.

### Service d'IA OpenAI

Le chatbot s'appuie sur un service d'IA externe d'OpenAI. L'application lui transmet les informations nécessaires au dialogue et affiche la réponse reçue. Cette fonctionnalité nécessite une configuration et un accès valides ; elle implique aussi de prendre en compte la confidentialité des données transmises et les éventuels coûts d'utilisation.

### Stockage de fichiers compatible S3

Les médias et ressources peuvent être stockés localement. Un stockage objet compatible avec l'API S3, utilisant RustFS dans une configuration optionnelle du projet, peut également être configuré. Ce composant permet de gérer les fichiers séparément des données relationnelles.

## 6.4. Déploiement, tests et supervision

### Docker et Docker Compose

Docker permet de conditionner une application et ses dépendances dans des conteneurs. Docker Compose décrit et démarre les services nécessaires à l'environnement du projet : application, base de données et composants complémentaires. Cette organisation facilite la reproduction d'un environnement, sans remplacer les étapes de sécurisation et de configuration de production.

### Nginx

Nginx joue le rôle de proxy inverse : il reçoit les requêtes et les redirige vers les services concernés. Il participe également à la configuration HTTPS. Les certificats et paramètres doivent être adaptés à l'environnement réellement déployé.

### JWT et contrôle des accès

JWT désigne un format de jeton utilisé ici pour transporter l'identité et les informations nécessaires aux contrôles d'accès de l'API. Les rôles distinguent les permissions des élèves, instructeurs et administrateurs. Les jetons et les secrets doivent être protégés : leur utilisation ne dispense pas de sécuriser l'ensemble de l'application.

### Tests et intégration continue

xUnit est utilisé pour des tests automatisés du code .NET ; le projet contient aussi des tests du client Flutter et des scénarios de bout en bout avec Playwright. GitHub Actions automatise des étapes de vérification. La présence de tests améliore la possibilité de détecter des régressions, mais ne prouve pas l'absence de défauts.

### Supervision

Le projet prévoit des contrôles de santé et une configuration optionnelle de supervision avec Prometheus et Grafana. Ces outils aident à observer l'état et les métriques des services lorsqu'ils sont activés et correctement configurés.

# 7. Qualité, sécurité et limites {#qualité-sécurité-et-limites}

## 7.1. Qualité

Le dépôt contient des tests unitaires, des tests d'intégration et des scénarios automatisés de bout en bout. Ils couvrent différents parcours, notamment certaines opérations sur les comptes et les cours. Leur couverture reste à développer et les résultats doivent être revérifiés dans l'environnement de démonstration ; ce rapport ne présente pas de mesure de performance ou de réussite pédagogique.

## 7.2. Sécurité et confidentialité

L'API utilise une authentification par jeton et des autorisations fondées sur les rôles. La configuration des secrets hors du code, l'utilisation de HTTPS, la gestion des sauvegardes et la protection des données des apprenants sont essentielles avant tout déploiement réel. Les échanges avec un service d'IA externe nécessitent une attention particulière aux données envoyées et aux obligations applicables.

## 7.3. Limites actuelles

- L'assistant IA dépend d'un service externe et peut produire des réponses incorrectes.
- Les recommandations ne sont pas nécessairement personnalisées si le modèle n'est pas entraîné ; leur qualité doit être mesurée.
- Le paiement réel dépend d'une configuration Stripe et d'une validation supplémentaires ; le parcours de paiement n'est pas intégré au mobile.
- Les tests, notamment sur certains services externes et sur les appareils mobiles, doivent être approfondis.
- Un déploiement public exige notamment un certificat reconnu, des sauvegardes vérifiées et une configuration de production adaptée.
- La présence des fonctionnalités dans le projet ne constitue pas une preuve de leur impact sur les résultats scolaires.

# 8. Conclusion et perspectives {#conclusion-et-perspectives}

EduPlatform propose un environnement qui réunit des cours, un suivi de progression, des évaluations et des outils de gestion pédagogique. Sa valeur pour les élèves réside principalement dans la centralisation des ressources, la possibilité d'apprendre à leur rythme et la disponibilité d'une aide complémentaire. Les interfaces web et mobile donnent accès à ces services à partir de différents supports.

La suite du projet pourrait porter sur l'évaluation de la plateforme auprès d'élèves et d'instructeurs, l'amélioration de la pertinence des recommandations et le renforcement des tests. La préparation d'un déploiement public, la validation des paiements réels, la protection des données et l'amélioration de l'accessibilité constituent également des axes importants. Ces perspectives permettront de vérifier si les bénéfices attendus se confirment dans des situations d'apprentissage réelles.

# 9. Références du projet {#références-du-projet}

Ce rapport a été préparé à partir du dépôt EduPlatform, en particulier de sa configuration Docker, des fichiers de projet .NET, du code des services et de la documentation du client mobile. Les documents suivants peuvent être consultés pour approfondir les aspects techniques :

- Documentation générale : [README.md](../README.md).
- Client mobile et fonctionnalités par rôle : [mobile/eduplatform_mobile/README.md](../mobile/eduplatform_mobile/README.md).
- Configuration des services : [docker-compose.yml](../docker-compose.yml).
- Migration et choix des bases relationnelles : [POSTGRESQL_MIGRATION.md](POSTGRESQL_MIGRATION.md).
- Vue d'ensemble technique : [PROJECT_OPERATIONS_GUIDE.md](PROJECT_OPERATIONS_GUIDE.md). Certaines indications historiques de ce guide doivent être confrontées à la configuration et au code actuels.

Les remerciements et la présentation peuvent être personnalisés avant la soutenance. La première page du document Word est volontairement laissée vide pour la page de garde.
