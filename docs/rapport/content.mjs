// Contenu du rapport de soutenance EduPlatform (texte, tableaux, pages a capturer).
// Le fichier build_report.mjs met en forme ce contenu dans un document Word.

export const meta = {
  title: 'EduPlatform',
  subtitle: "Plateforme d'apprentissage en ligne (web et mobile)",
  kind: 'Rapport de soutenance',
  fields: [
    ['Réalisé par', '[Prénom NOM — à compléter]'],
    ['Encadrant', "[Nom de l'encadrant — à compléter]"],
    ['Établissement et filière', '[À compléter]'],
    ['Année universitaire', '[2026-2027 — à compléter]'],
    ['Soutenance', '[Date — janvier 2027]'],
  ],
  url: 'https://srv2324033.hstgr.cloud',
  repo: 'https://github.com/mRmohammedammari/EduPlatform',
};

export const thanks = [
  "Je tiens à remercier toutes les personnes qui m'ont accompagné et soutenu dans la réalisation de ce projet.",
  "J'adresse mes sincères remerciements à mon encadrant pour ses conseils, sa disponibilité et les orientations qui m'ont permis de progresser tout au long de ce travail.",
  "Je remercie également les membres du jury pour l'intérêt qu'ils portent à ce projet et pour le temps consacré à son évaluation.",
  "Enfin, je remercie ma famille, mes amis et toutes les personnes qui m'ont encouragé durant mon parcours.",
];

// ---------------------------------------------------------------- 1 à 3
export const intro = [
  "La transformation numérique a modifié les façons d'enseigner et d'apprendre : un élève peut aujourd'hui consulter des cours, vérifier ses connaissances et suivre sa progression à distance, depuis un ordinateur ou un téléphone.",
  "EduPlatform est une plateforme d'apprentissage en ligne qui réunit ces usages dans un seul espace. Elle propose un catalogue de cours, une lecture module par module, des tests à choix multiples (QCM), un suivi de progression, des certificats, un assistant conversationnel et des recommandations. Trois profils l'utilisent : l'étudiant, l'instructeur qui crée les cours, et l'administrateur qui supervise la plateforme.",
  "Ce rapport présente le contexte et les objectifs du projet, son architecture, l'ensemble des langages, outils et méthodes utilisés, la démarche de test et de correction menée avant la soutenance, puis les pages de l'application avec leurs captures d'écran. Il se termine par les limites actuelles et les perspectives.",
];

export const context = {
  paras: [
    "L'apprentissage à distance offre de la souplesse, mais il disperse souvent les ressources : les cours sur un site, les vidéos ailleurs, les exercices sur un troisième outil. L'élève perd alors la vue d'ensemble de sa progression et l'instructeur ne dispose pas d'un suivi consolidé.",
    "Le problème traité est le suivant : comment proposer un environnement d'apprentissage numérique qui centralise les contenus, accompagne l'élève dans sa progression et donne aux instructeurs et aux administrateurs les outils pour gérer et superviser la plateforme ?",
  ],
  needs: [
    'faciliter la recherche et la consultation des cours ;',
    "permettre à chaque élève de retrouver son avancement à tout moment ;",
    'proposer un moyen de vérifier les connaissances acquises et de les certifier ;',
    "fournir une aide complémentaire lorsque l'élève rencontre une difficulté ;",
    'donner aux instructeurs des outils pour créer, publier et suivre leurs cours ;',
    "permettre aux administrateurs de valider les contenus et de superviser les utilisateurs ;",
    "garantir la sécurité des comptes et des contenus, et la disponibilité du service.",
  ],
};

export const roles = [
  ['Étudiant', "Découvre le catalogue, s'inscrit à un cours, suit les modules, passe les tests, consulte sa progression, ses notifications et ses certificats, donne son avis."],
  ['Instructeur', 'Crée ses cours (modules, ressources, QCM) et des activités ludiques, soumet ses cours à validation, consulte les statistiques de ses tests et la liste de ses étudiants.'],
  ['Administrateur', "Valide ou rejette les cours soumis, gère les utilisateurs et leurs rôles, modère les avis, consulte le journal d'audit et les indicateurs globaux."],
];

export const features = [
  ['Catalogue et recherche', 'Recherche par mot-clé, filtres par catégorie, niveau et note, tri, pagination. Les filtres sont conservés dans l\'adresse de la page.'],
  ['Parcours d\'apprentissage', 'Lecture module par module avec reprise là où l\'élève s\'est arrêté, validation des modules et pourcentage d\'avancement.'],
  ['Évaluations', 'Test par cours avec seuil de réussite de 60 %, correction détaillée, historique des tentatives et résultats. Questions à choix unique (QCM) et exercices interactifs par glisser-déposer : associer, remettre dans l\'ordre, texte à trous (points partiels).'],
  ['Activités ludiques', "Page dédiée où les enseignants créent des jeux pédagogiques à partir de 12 modèles inspirés de Wordwall : quiz, quiz télévisé, roue aléatoire, ouvrir la boîte, anagramme, démêler, trier par groupe, apparier, fiches de révision, cartes aléatoires, texte à trous et trouver la correspondance. Parcours en trois temps : choisir un modèle, saisir le contenu, jouer. Les activités sont visibles par tous les utilisateurs connectés."],
  ['Certificats', 'Certificat de réussite en PDF avec code QR et page publique de vérification.'],
  ['Suivi et motivation', "Tableau de bord de progression avec points d'expérience, niveau, objectif hebdomadaire et badges."],
  ['Notifications', 'Notifications dans l\'application, avec livraison en temps réel (SignalR) et préférences.'],
  ['Assistant et recommandations', "Assistant conversationnel (service d'IA optionnel) et recommandations de cours calculées par un modèle de filtrage collaboratif (ML.NET)."],
  ['Publication contrôlée', 'Un cours passe par les états brouillon, en attente de validation, approuvé (publié), rejeté avec motif, puis archivé.'],
  ['Administration', "Gestion des utilisateurs et des rôles, suspension de compte, catégories, modération des avis, journal d'audit et export CSV."],
  ['Application mobile', "Client Android (Flutter) qui utilise la même API que le site : catalogue, lecture, tests, activités ludiques (12 modèles : jouer, créer et modifier), notifications et espaces instructeur et administrateur."],
];

// ---------------------------------------------------------------- 4 architecture
export const archIntro = [
  "EduPlatform suit une architecture en couches, découpée en plusieurs projets .NET qui partagent des bibliothèques communes. Deux clients (le site web et l'application mobile) parlent à une API unique, qui s'appuie sur plusieurs bases de données spécialisées. Un reverse proxy Nginx est le seul composant exposé à Internet.",
];

export const projects = [
  ['EduPlatform.Web', 'Interface web en Blazor Server : pages Razor, styles CSS, scripts JavaScript de session et de notifications. Elle appelle l\'API par HTTP.'],
  ['EduPlatform.API', "API REST ASP.NET Core : contrôleurs (cours, tests, progression, certificats, administration…), authentification JWT, limitation de débit, SignalR, supervision."],
  ['EduPlatform.Core', 'Cœur métier partagé : modèles, services (authentification, paiement), validation, assainissement du HTML.'],
  ['EduPlatform.Data', "Accès aux données : contexte Entity Framework Core (PostgreSQL ou SQL Server), dépôts Cassandra, cache Redis."],
  ['EduPlatform.BigData', "Traitement des événements : producteur et consommateur Kafka, analyses, modèle de recommandation ML.NET."],
  ['EduPlatform.Tests', 'Tests automatisés xUnit : unitaires et d\'intégration (EF Core en mémoire, WebApplicationFactory).'],
  ['mobile/eduplatform_mobile', 'Application Flutter (Dart) : écrans étudiant, instructeur et administrateur.'],
  ['scripts/', "Scripts d'initialisation, de déploiement, de sauvegarde, de génération du catalogue de cours et de tests de bout en bout."],
  ['nginx/, monitoring/, docs/', 'Configuration du reverse proxy, de la supervision (Prometheus, Grafana, Loki) et documentation du projet.'],
];

export const dataChoices = [
  ['PostgreSQL 16', 'Utilisateurs, cours, modules, questions, inscriptions, avis, notifications, journal d\'audit.', 'Données relationnelles qui exigent des contraintes d\'intégrité et des transactions.'],
  ['Cassandra 4.1', "Activités des élèves, résultats de tests, historique du chatbot.", "Écritures très nombreuses, organisées par utilisateur et par date : un modèle adapté aux séries temporelles."],
  ['Redis 7.2', 'Cache du catalogue, compteur de tentatives de connexion.', "Lecture en mémoire très rapide pour soulager la base principale."],
  ['Kafka', "Flux d'événements d'activité et de résultats de tests.", "Découple l'enregistrement d'une action de son traitement (statistiques, recommandations)."],
  ['Stockage de fichiers', 'Miniatures, ressources de cours, médias.', "Disque du serveur par défaut, stockage objet compatible S3 (RustFS) en option."],
];

export const flowSteps = [
  "L'étudiant répond au QCM dans la page Blazor et clique sur « Soumettre le test ».",
  "La page Web appelle l'API (POST /api/tests/{cours}/submit) avec son jeton JWT.",
  "L'API vérifie le jeton, le rôle et l'inscription au cours, puis calcule le score à partir des bonnes réponses stockées en base.",
  "Le résultat est écrit dans Cassandra, et un événement est publié sur Kafka pour les statistiques.",
  "Une notification (« Test réussi » ou « Test terminé ») est enregistrée dans PostgreSQL et envoyée en temps réel par SignalR.",
  "La réponse revient à la page, qui affiche le score, la décision et la correction question par question.",
];

export const deployParas = [
  "La production tourne sur un serveur privé virtuel Hostinger (Ubuntu 24.04, 2 vCPU, 8 Go de RAM, 100 Go de disque). Tous les services sont des conteneurs Docker orchestrés par Docker Compose sur un réseau interne isolé : seuls les ports 80 et 443 de Nginx sont ouverts, grâce au pare-feu UFW.",
  "Nginx termine le HTTPS avec un certificat Let's Encrypt renouvelé automatiquement, redirige HTTP vers HTTPS et ajoute les en-têtes de sécurité. Les secrets (mot de passe de base, clé JWT) sont dans un fichier d'environnement réservé au serveur, jamais dans le dépôt. Une sauvegarde automatique est planifiée chaque nuit, avec un test de restauration chaque semaine.",
  "Le déploiement est entièrement scripté : le script deploy.sh récupère le code, sauvegarde les données, reconstruit les images, redémarre les services puis contrôle leur santé et exécute des tests de fumée.",
];

// ---------------------------------------------------------------- 5 outils
// [nom, catégorie ou version, rôle dans EduPlatform, description]
export const toolGroups = [
  {
    title: '5.1. Langages',
    intro: 'Chaque langage a été choisi pour la partie du projet où il est le plus adapté.',
    rows: [
      ['C#', "Langage principal : API, interface Blazor, accès aux données, tests", "Langage orienté objet fortement typé de Microsoft, exécuté par la plateforme .NET. Il combine la sécurité du typage et des outils de développement très complets."],
      ['HTML et Razor', "Structure des pages web", "HTML décrit le contenu d'une page. Razor permet d'y mélanger du code C# pour générer les pages dynamiquement (composants Blazor)."],
      ['CSS', "Mise en forme de l'interface", "Langage de feuilles de style : couleurs, disposition, adaptation aux petits écrans (responsive)."],
      ['JavaScript', 'Session du navigateur, notifications temps réel, outils de test', "Langage du navigateur. Ici : gestion de la session et du client SignalR, et scripts de tests de bout en bout (Node.js)."],
      ['Dart', "Application mobile", "Langage de Google utilisé par le framework Flutter pour écrire une application compilée pour Android et iOS."],
      ['SQL', 'Données relationnelles (PostgreSQL, SQL Server)', "Langage standard d'interrogation de bases relationnelles. Utilisé en PostgreSQL pour la production et en T-SQL pour les scripts d'origine SQL Server ; les cours du catalogue y sont chargés par script."],
      ['CQL', 'Données Cassandra', "Cassandra Query Language : langage proche du SQL pour créer les tables Cassandra et lire l'historique d'activité et les résultats de tests."],
      ['Python', "Génération du catalogue de cours", "Langage de script utilisé pour produire de façon reproductible les 13 cours, 52 modules et 52 questions, en SQL pour SQL Server et pour PostgreSQL."],
      ['PowerShell et Bash', "Automatisation", "Langages de scripts de Windows et de Linux : initialisation de la plateforme, déploiement, sauvegardes, tests."],
      ['YAML, Dockerfile, conf Nginx', "Infrastructure décrite en code", "Formats déclaratifs pour Docker Compose, GitHub Actions, la construction des images et la configuration du reverse proxy."],
      ['Markdown', 'Documentation', "Format de texte simple utilisé pour les guides du dossier docs/ (architecture, déploiement, sécurité, tests…)."],
    ],
  },
  {
    title: '5.2. Plateformes et frameworks',
    intro: null,
    rows: [
      ['.NET 10', 'Plateforme d\'exécution de toute la solution serveur', "Plateforme de développement et d'exécution de Microsoft (version à support long terme). Fournit le runtime, les bibliothèques de base et les outils de compilation."],
      ['ASP.NET Core', "API REST", "Framework web de .NET : routage, contrôleurs, authentification, injection de dépendances, middlewares, limitation de débit."],
      ['Blazor Server', 'Interface web', "Framework d'interface où les composants C# s'exécutent sur le serveur et mettent à jour la page du navigateur par une connexion temps réel."],
      ['Entity Framework Core 10', 'Accès à la base relationnelle', "Mappeur objet-relationnel : manipule les tables comme des objets C#, génère le SQL et gère les migrations du schéma."],
      ['SignalR', 'Notifications en temps réel', "Bibliothèque de communication temps réel (WebSocket avec repli) entre le serveur et les clients web et mobile."],
      ['ML.NET', 'Recommandations de cours', "Bibliothèque d'apprentissage automatique de .NET ; utilisée ici avec un modèle de factorisation de matrice (filtrage collaboratif)."],
      ['Swagger / OpenAPI', "Documentation de l'API", "Génère automatiquement une description interactive des routes de l'API (Swashbuckle)."],
      ['Flutter', 'Application mobile', "Framework de Google qui produit des applications natives à partir d'un seul code Dart."],
    ],
  },
  {
    title: '5.3. Bibliothèques principales',
    intro: "Les bibliothèques sont ajoutées au projet par le gestionnaire de paquets NuGet (.NET) ou pub (Flutter).",
    rows: [
      ['Npgsql', 'Pilote PostgreSQL pour EF Core', "Permet à Entity Framework de communiquer avec PostgreSQL."],
      ['CassandraCSharpDriver', 'Pilote Cassandra', "Client officiel pour exécuter les requêtes CQL depuis C#."],
      ['StackExchange.Redis', 'Client Redis', "Accès au cache et au compteur de tentatives de connexion."],
      ['Confluent.Kafka', 'Client Kafka', "Publication et consommation des événements d'activité."],
      ['BCrypt.Net-Next', 'Hachage des mots de passe', "Algorithme conçu pour résister aux attaques par force brute (coût adaptatif, sel intégré)."],
      ['JwtBearer et System.IdentityModel.Tokens.Jwt', 'Authentification par jeton', "Émission et validation des jetons JWT signés qui identifient l'utilisateur et son rôle."],
      ['FluentValidation', 'Validation des données', "Règles de validation lisibles sur les données envoyées à l'API."],
      ['HtmlSanitizer', "Protection contre l'injection de code", "Nettoie le HTML des contenus de cours pour empêcher les attaques XSS."],
      ['QRCoder', 'Code QR des certificats', "Génère le code QR qui mène à la page publique de vérification."],
      ['Stripe.net', 'Paiement en ligne (optionnel)', "Client du service de paiement Stripe : session de paiement et webhook signé."],
      ['Minio', 'Stockage objet compatible S3', "Client pour envoyer les médias vers un stockage objet (RustFS) en option."],
      ['OpenTelemetry', 'Traces et métriques', "Standard d'observabilité : mesure les requêtes et exporte les données vers un collecteur."],
      ['Packages Flutter', 'Application mobile', "http (appels API), flutter_secure_storage (jetons chiffrés), signalr_netcore (temps réel), video_player (vidéos), file_selector et open_filex (fichiers), google_fonts (polices)."],
    ],
  },
  {
    title: '5.4. Données et infrastructure applicative',
    intro: null,
    rows: [
      ['PostgreSQL 16', 'Base relationnelle de production', "Système de gestion de bases de données relationnelles open source, robuste et conforme au SQL. Les données ont été migrées depuis SQL Server avec vérification d'intégrité."],
      ['SQL Server 2022', "Base d'origine", "Base relationnelle de Microsoft utilisée au début du projet ; conservée comme option de retour arrière en développement."],
      ['Apache Cassandra 4.1', 'Base NoSQL distribuée', "Base orientée colonnes conçue pour de très forts volumes d'écritures : historique d'activité, résultats de tests, conversations."],
      ['Redis 7.2', 'Cache en mémoire', "Base clé-valeur en mémoire : cache du catalogue, compteurs de sécurité."],
      ['Apache Kafka et Zookeeper', "Bus d'événements", "Plateforme de messagerie en flux : les actions des élèves sont publiées puis traitées de façon asynchrone."],
      ['RustFS', 'Stockage objet S3 (optionnel)', "Serveur de stockage compatible avec l'interface Amazon S3, pour les médias des cours."],
    ],
  },
  {
    title: '5.5. Déploiement et exploitation',
    intro: null,
    rows: [
      ['Docker et Docker Compose', 'Conteneurisation', "Docker empaquette chaque service avec ses dépendances ; Compose décrit et lance l'ensemble (API, Web, bases, Nginx…) avec un seul fichier."],
      ['Nginx 1.27', 'Reverse proxy', "Serveur web qui reçoit tout le trafic, termine le HTTPS, route vers le site ou l'API et applique les en-têtes de sécurité."],
      ['Let\'s Encrypt et Certbot', 'Certificats HTTPS', "Autorité de certification gratuite et outil qui obtient et renouvelle automatiquement le certificat du site."],
      ['Ubuntu 24.04, UFW, fail2ban', 'Système et durcissement', "Système Linux du serveur, pare-feu limité aux ports 22, 80 et 443, et blocage automatique des adresses qui multiplient les échecs de connexion SSH."],
      ['Hostinger (VPS KVM 2)', 'Hébergement', "Serveur privé virtuel de 2 vCPU, 8 Go de RAM et 100 Go de disque qui héberge la production."],
      ['SSH', 'Administration à distance', "Connexion chiffrée au serveur, par clé uniquement (mot de passe et accès root désactivés)."],
      ['Git et GitHub', 'Versionnement et dépôt distant', "Git garde l'historique des modifications ; GitHub héberge le dépôt et exécute les workflows d'intégration continue."],
      ['GitHub Actions', 'Intégration continue', "Compile, teste, mesure la couverture, construit les images et lance une pile éphémère pour les tests de bout en bout."],
    ],
  },
  {
    title: '5.6. Tests et qualité',
    intro: null,
    rows: [
      ['xUnit', 'Tests unitaires et d\'intégration .NET', "Framework de tests de .NET : chaque test vérifie un comportement précis du code."],
      ['EF Core InMemory et WebApplicationFactory', 'Tests sans dépendances externes', "Base en mémoire et serveur de test intégré pour tester les contrôleurs et les routes sans lancer l'infrastructure."],
      ['Coverlet et ReportGenerator', 'Couverture de code', "Mesurent la part du code exécutée par les tests et produisent un rapport HTML."],
      ['Playwright', 'Tests de bout en bout', "Pilote un vrai navigateur pour rejouer des parcours complets (catalogue, publication, modération)."],
      ['axe-core', 'Accessibilité', "Contrôle automatique des règles d'accessibilité WCAG 2.1 sur les pages principales."],
      ['Lighthouse CI', 'Performance et bonnes pratiques', "Audit automatique des pages publiques (performance et accessibilité)."],
      ['Scénarios fonctionnels HTTP', 'Recette finale', "Trois jeux de scénarios écrits pour la soutenance (63, 90 et 36 étapes) qui rejouent les parcours instructeur, étudiant et administrateur contre le serveur déployé."],
    ],
  },
  {
    title: '5.7. Supervision',
    intro: "Ces outils sont fournis dans le projet sous forme de profil Docker Compose optionnel ; ils ne sont pas activés sur le serveur de démonstration.",
    rows: [
      ['Prometheus et Alertmanager', 'Métriques et alertes', "Prometheus collecte les métriques de l'API ; Alertmanager envoie des alertes (webhook) en cas d'anomalie."],
      ['Grafana', 'Tableaux de bord', "Visualise les métriques et les journaux sous forme de graphiques."],
      ['Loki et Promtail', 'Journaux centralisés', "Collectent et interrogent les journaux des conteneurs."],
      ['Contrôles de santé', 'Surveillance', "Route /health de l'API et contrôles de santé Docker de chaque service."],
    ],
  },
  {
    title: '5.8. Outils de développement',
    intro: null,
    rows: [
      ['Docker Desktop', 'Environnement local', "Permet de lancer toute la pile en local avant le déploiement."],
      ['Node.js', 'Scripts de test', "Exécute les scripts Playwright et les scénarios fonctionnels."],
      ['Flutter SDK et Android SDK', 'Construction du mobile', "Compilent l'application Flutter en APK Android."],
      ['Navigateur et outils de développement', 'Recette en interface', "Parcours manuels des pages, inspection des erreurs de console et des requêtes réseau."],
      ['Assistant de développement par IA (Claude Code)', 'Aide à la recette et aux corrections', "A servi à écrire les scénarios de test, à diagnostiquer des défauts, à corriger le code et à générer ce rapport ; chaque modification a été vérifiée par les tests et par des parcours en interface."],
    ],
  },
];

// ---------------------------------------------------------------- 6 méthodes
export const methods = [
  ['Développement incrémental par phases', "Le travail est découpé en phases successives (fondations et sécurité, authentification, interface, fonctionnalités avancées, tests, déploiement, supervision, paiement, mobile) et en lots d'amélioration de l'interface. Chaque phase livre un résultat utilisable."],
  ['Architecture en couches', "Séparation nette entre présentation (Web, mobile), logique d'accès (API), cœur métier (Core), accès aux données (Data) et traitement d'événements (BigData). Elle limite les dépendances et facilite les tests."],
  ['API REST et clients légers', "Toute la logique est derrière une API REST unique, consommée par le site et l'application mobile : les règles de sécurité sont appliquées une seule fois, côté serveur."],
  ['Persistance polyglotte', "Chaque type de donnée est stocké dans la base la plus adaptée : relationnel (PostgreSQL), séries temporelles (Cassandra), cache (Redis), flux (Kafka)."],
  ['Architecture orientée événements', "Les actions des élèves sont publiées sur Kafka et traitées de façon asynchrone, ce qui évite de ralentir les requêtes de l'utilisateur."],
  ['Conteneurisation et infrastructure décrite en code', "Docker Compose, les fichiers Nginx et les scripts de déploiement décrivent l'infrastructure de façon reproductible : le même code déploie une machine locale ou le serveur de production."],
  ['Intégration et livraison continues', "Chaque envoi de code déclenche la compilation, les tests, la mesure de couverture, la construction des images et des tests de bout en bout sur une pile éphémère."],
  ['Pyramide de tests', "Tests unitaires, tests d'intégration, tests de bout en bout dans un navigateur, accessibilité, performance, puis scénarios métier complets joués contre le serveur déployé."],
  ['Sécurité dès la conception', "Authentification par JWT avec jetons de rafraîchissement à rotation, mots de passe hachés (BCrypt), contrôle d'accès par rôle, limitation de débit, CORS restreint, HSTS, assainissement du HTML, journal d'audit, secrets hors dépôt, contenu réservé aux inscrits."],
  ['Observabilité', "Journaux structurés avec identifiant de session, contrôles de santé, métriques et traces OpenTelemetry, tableaux de bord optionnels."],
  ['Gestion de version', "Git avec branches de fonctionnalité fusionnées dans la branche principale, messages de commit normalisés (feat, fix, test, docs) qui racontent l'évolution du projet."],
  ['Migration de données contrôlée', "Passage de SQL Server à PostgreSQL avec un outil de migration et une vérification de l'intégrité des données, sans perte."],
  ['Recette finale en conditions réelles', "Avant la soutenance : tests exploratoires dans un vrai navigateur pour chaque rôle, scénarios automatiques rejoués après chaque correction, déploiement et nouvelle vérification."],
  ['Documentation continue', "Guides techniques dans le dossier docs/ (architecture, déploiement, sécurité, tests, dépannage), mis à jour avec le code."],
];

// ---------------------------------------------------------------- 7 résultats de recette
export const testSummary = [
  ['Tests automatisés .NET', "129 tests xUnit (unitaires et d'intégration), rejoués le 1er janvier 2027 sur le SDK .NET 10 : 129 réussis, 0 échec. Ils incluent 25 tests du moteur d'exercices interactifs et 29 tests de validation du contenu des activités ludiques."],
  ['Tests de bout en bout (Playwright)', 'Parcours public, étudiant, instructeur, administrateur ; publication et modération ; accessibilité (axe) ; audit Lighthouse.'],
  ['Scénarios fonctionnels n°1', "63 étapes : création de cours, QCM, validation, publication, inscription, progression, tests, certificat, avis, statistiques. Résultat : 63 réussies sur 63."],
  ['Scénarios fonctionnels n°2', "90 étapes : pages publiques et en-têtes de sécurité, authentification, administration, droits, prérequis, ressources, paiement, chatbot. Résultat : 90 réussies sur 90."],
  ['Scénarios fonctionnels n°3', "36 étapes sur les exercices interactifs : création et validation (10 cas refusés), droits, vue étudiant mélangée sans solution, points partiels, réponses mal formées, modification et suppression. Résultat : 36 réussies sur 36."],
  ['Activités ludiques (recette)', "Vérification sur le site en production : création de 12 activités, une par modèle ; création refusée à un étudiant (403), suppression refusée à un non-propriétaire (403), accès sans connexion refusé (401), quiz sans bonne réponse refusé (400). Les 12 jeux ont été joués jusqu'au bout côté étudiant, puis la création, la modification et les messages d'erreur ont été vérifiés côté instructeur."],
  ['Parcours en interface', "Navigateur piloté pour les rôles étudiant, instructeur et administrateur : lecture, tests, certificat, création de cours, validation, utilisateurs, avis, audit."],
];

export const defects = [
  ['Sécurité', "Le contenu des modules était lisible sans inscription par l'API.", "Contenu réservé à l'auteur, aux admins et aux inscrits ; titres et durées restent publics."],
  ['Sécurité', "Le plan « Free » pouvait être choisi sur un cours payant.", "Refusé pour tout cours qui a un prix."],
  ['Sécurité', "La passerelle de paiement de démonstration validait n'importe quel paiement en production.", "Désactivée en production : réponse 503 tant que Stripe n'est pas configuré."],
  ['Sécurité', "Un compte suspendu ou rétrogradé gardait son accès jusqu'à l'expiration du jeton.", "État du compte revérifié à chaque requête."],
  ['Sécurité', "Un administrateur pouvait se suspendre ou se rétrograder lui-même.", "Refusé ; changements de rôle et suspensions ajoutés au journal d'audit."],
  ['Sécurité', "Les actions de modération des cours n'étaient pas auditées.", "Approbation, rejet, publication, archivage et suppression sont journalisés."],
  ['Fonctionnel', "La page de gestion d'un cours brouillon affichait « Cours introuvable ».", "L'auteur peut lister les ressources d'un cours non publié ; un panneau en échec ne masque plus la page."],
  ['Fonctionnel', "La page Notifications plantait la session (adresse interne utilisée pour le temps réel).", "Adresse publique utilisée ; l'échec du temps réel n'est plus bloquant."],
  ['Fonctionnel', "Un cours comptait comme terminé dès un seul module fini (XP et badge faux).", "Un cours est terminé quand tous ses modules le sont."],
  ['Fonctionnel', "Pourcentages de progression incohérents entre le profil, la lecture et la liste de l'instructeur.", "Règle unique : modules terminés divisés par modules."],
  ['Fonctionnel', "Compteurs du tableau de bord administrateur à zéro et libellés « Activerr ».", "Noms de champs rétablis."],
  ['Interface', "Une erreur d'action masquait toute la liste sur les pages administrateur.", "L'erreur s'affiche en bandeau au-dessus de la liste."],
  ['Interface', "Icônes et étoiles remplacées par « ? » (perte d'encodage).", "Icônes restaurées."],
  ['Encodage', "22 fichiers contenaient des octets Latin-1 isolés ; le schéma Cassandra ne se créait pas entièrement.", "Fichiers convertis en UTF-8 sans modifier leur contenu."],
  ['Déploiement', "Le script de déploiement échouait sur un serveur neuf (sauvegarde avant création du schéma).", "Sauvegarde ignorée tant que le schéma n'existe pas."],
  ['Sécurité', "En-têtes de sécurité envoyés en double par Nginx et l'application.", "Chaque en-tête n'apparaît plus qu'une fois."],
  ['Robustesse', "Le chatbot acceptait un message vide.", "Réponse 400 pour un message vide ou trop long."],
];

// ---------------------------------------------------------------- 8 pages
// slug = nom du fichier image attendu dans docs/rapport/captures/
export const pageGroups = [
  {
    title: '8.1. Pages publiques',
    pages: [
      { slug: 'web-accueil', name: "Accueil", route: '/', role: 'Visiteur', desc: "Présente la plateforme, ses chiffres clés (formations, catégories, modules) et les cours mis en avant.", items: ["Bandeau d'accueil et boutons « Explorer les cours » et « Commencer gratuitement »", 'Statistiques réelles du catalogue', 'Barre de recherche et menu de navigation'] },
      { slug: 'web-explorer', name: 'Explorer les cours', route: '/explore', role: 'Visiteur', desc: 'Catalogue complet avec recherche, filtres et tri.', items: ['Filtres par catégorie, niveau et note, tri', 'Cartes de cours : catégorie, niveau, durée, note moyenne, nombre de modules', 'Filtres conservés dans l\'adresse de la page'] },
      { slug: 'web-detail-cours', name: "Détail d'un cours", route: '/courses/{id}', role: 'Visiteur ou étudiant', desc: "Présente le programme, les plans et les avis d'un cours.", items: ['Programme : modules avec durée, verrouillés tant que l\'on n\'est pas inscrit', "Choix du plan d'inscription", 'Avis des apprenants et répartition des notes'] },
      { slug: 'web-connexion', name: 'Connexion', route: '/login', role: 'Visiteur', desc: "Formulaire de connexion avec option « Se souvenir de moi ».", items: ['Email et mot de passe', 'Lien vers la création de compte'] },
      { slug: 'web-inscription', name: 'Inscription', route: '/register', role: 'Visiteur', desc: "Création d'un compte étudiant.", items: ['Prénom, nom, email, mot de passe', 'Validation des champs'] },
      { slug: 'web-contact', name: 'Contact', route: '/contact', role: 'Visiteur', desc: "Informations de contact.", items: [] },
      { slug: 'web-cgu', name: "Conditions d'utilisation", route: '/terms', role: 'Visiteur', desc: "Conditions générales d'utilisation de la plateforme.", items: [] },
      { slug: 'web-confidentialite', name: 'Confidentialité', route: '/privacy', role: 'Visiteur', desc: 'Politique de confidentialité et de traitement des données.', items: [] },
    ],
  },
  {
    title: "8.2. Espace de l'étudiant",
    pages: [
      { slug: 'web-lecture', name: "Lecture d'un cours", route: '/courses/{id}/learn', role: 'Étudiant inscrit', desc: "Lecture module par module avec reprise de la progression.", items: ['Liste des modules avec coche pour les modules terminés et pourcentage', 'Contenu du module, bouton « Marquer le module comme terminé »', 'Bouton « Module suivant » puis « Voir mon certificat »'] },
      { slug: 'web-test-qcm', name: 'Test (QCM)', route: '/courses/{id}/test', role: 'Étudiant inscrit', desc: "Questions à choix multiples et correction.", items: ['Questions avec choix uniques', 'Résultat : points, pourcentage, décision de réussite', 'Révision question par question avec la bonne réponse'] },
      { slug: 'web-test-exercices', name: 'Test avec exercices interactifs', route: '/courses/{id}/test', role: 'Étudiant inscrit', desc: "Le test d'un cours peut mêler QCM et exercices à glisser-déposer, corrigés automatiquement.", items: ['Texte à trous : glisser un mot de la banque dans chaque trou (mots en trop possibles)', 'Association : glisser chaque réponse vers le bon terme', 'Remise dans l\'ordre : glisser les éléments ou utiliser les flèches', 'Sans souris : clic sur un mot puis sur l\'emplacement', 'Correction avec points partiels : un trou, une paire ou un élément juste rapporte sa part'] },
      { slug: 'web-activites', name: 'Activités', route: '/activites', role: 'Tout utilisateur connecté (création : instructeur)', desc: "Galerie des 12 modèles d'activités et liste des activités existantes.", items: ['Modèles : quiz, quiz télévisé, roue, boîtes, anagramme, démêler, tri par groupe, apparier, fiches, cartes, texte à trous, correspondance', 'Liste « Mes activités » ou « Communauté », filtre par modèle', 'Les étudiants voient seulement la liste et peuvent jouer'] },
      { slug: 'web-activite-jeu', name: "Jouer une activité", route: '/activites/{id}', role: 'Tout utilisateur connecté', desc: "Lecteur de l'activité choisie (ici : trier par groupe, avec vérification).", items: ['Glisser-déposer ou toucher un élément puis sa destination', 'Correction immédiate : éléments en vert ou en rouge et score', "Boutons « Modifier le contenu » et « Supprimer » réservés à l'auteur et à l'administrateur"] },
      { slug: 'web-certificat', name: 'Certificat de réussite', route: '/courses/{id}/certificate', role: 'Étudiant ayant réussi', desc: 'Certificat consultable en ligne et téléchargeable en PDF.', items: ['Nom, cours, score et date', 'Identifiant et code QR de vérification', 'Bouton « Télécharger le PDF »'] },
      { slug: 'web-profil', name: 'Mon profil', route: '/profile', role: 'Étudiant', desc: "Informations du compte et liste des inscriptions.", items: ['Modification du profil et export des données personnelles', 'Inscriptions avec pourcentage de progression', 'Statistiques : cours inscrits, terminés, en cours'] },
      { slug: 'web-progression', name: 'Ma progression', route: '/progress', role: 'Étudiant', desc: "Tableau de bord de motivation et de suivi.", items: ["Points d'expérience, niveau et progression moyenne", 'Objectif de la semaine et série de jours actifs', 'Badges et graphique par cours'] },
      { slug: 'web-activite', name: 'Mon activité', route: '/activity', role: 'Étudiant', desc: "Historique des actions récentes (modules ouverts, tests…).", items: [] },
      { slug: 'web-notifications', name: 'Notifications', route: '/notifications', role: 'Étudiant', desc: "Notifications reçues, avec réception en temps réel.", items: ['Résultats de tests, inscriptions, modules terminés', 'Bouton « Marquer lu » et préférence de réception'] },
      { slug: 'web-recommandations', name: 'Recommandations', route: '/recommendations', role: 'Étudiant', desc: "Cours suggérés par le modèle de recommandation.", items: [] },
      { slug: 'web-assistant', name: 'Assistant', route: '/chat', role: 'Étudiant', desc: "Assistant conversationnel d'aide à l'apprentissage.", items: [] },
      { slug: 'web-paiement', name: 'Paiement', route: '/payment/complete', role: 'Étudiant', desc: "Page de retour du paiement en ligne pour un cours payant (Stripe, lorsqu'il est configuré). La capture montre la page ouverte sans paiement valide : elle affiche « Les informations de retour du paiement sont incomplètes » et un bouton de retour au cours. Le message « Paiement confirmé » n'a pas pu être capturé, Stripe n'étant pas configuré.", items: ['Paiement confirmé : message de succès et bouton « Accéder au cours »', 'Retour incomplet ou paiement non vérifié : message d\'erreur et bouton « Retour au cours »'] },
    ],
  },
  {
    title: "8.3. Espace de l'instructeur",
    pages: [
      { slug: 'instructeur-espace', name: 'Espace enseignant', route: '/instructor', role: 'Instructeur', desc: "Création d'un cours et liste de ses cours avec leur statut.", items: ['Formulaire de création (titre, catégorie, niveau, durée, description, prix)', 'Cartes des cours : brouillon, en attente, publié'] },
      { slug: 'instructeur-cours', name: "Gestion d'un cours", route: '/instructor/courses/{id}', role: 'Instructeur', desc: "Édition d'un cours à l'aide d'onglets.", items: ['Informations et prérequis', 'Modules : ajout, modification, ordre', 'Ressources téléchargeables', 'Test : QCM et exercices interactifs (associer, ordonner, texte à trous) avec aperçu des trous', 'Statistiques du test et retour des apprenants', 'Liste des étudiants inscrits avec leur progression'] },
      { slug: 'instructeur-activite-editeur', name: "Création d'une activité", route: '/activites/nouvelle/{modèle}', role: 'Instructeur', desc: "Saisie du contenu d'une activité : ici le modèle Quiz.", items: ['Titre de l\'activité puis contenu adapté au modèle (questions et bonne réponse, lignes de texte, paires, groupes, texte à trous entre [[crochets]])', 'Contrôles : titre obligatoire, nombre minimal d\'éléments, une seule bonne réponse par question', "Case « Visible par tous les utilisateurs connectés »"] },
    ],
  },
  {
    title: "8.4. Espace de l'administrateur",
    pages: [
      { slug: 'admin-tableau-de-bord', name: 'Tableau de bord administrateur', route: '/admin', role: 'Administrateur', desc: "Indicateurs globaux de la plateforme et gestion des catégories.", items: ['Utilisateurs, comptes actifs et suspendus, cours, modules, inscriptions', 'Analytics globales et cours les plus suivis', 'Catégories : ajout, activation et désactivation'] },
      { slug: 'admin-cours-a-valider', name: 'Cours à valider', route: '/admin/courses', role: 'Administrateur', desc: "File des cours soumis par les instructeurs.", items: ['Bouton « Approuver » (publication immédiate)', 'Rejet avec motif obligatoire'] },
      { slug: 'admin-utilisateurs', name: 'Gestion des utilisateurs', route: '/admin/users', role: 'Administrateur', desc: "Liste, recherche et gestion des comptes.", items: ['Filtre par rôle et recherche par nom ou email', "Changement de rôle, suspension et réactivation avec confirmation", "Aucune action possible sur son propre compte"] },
      { slug: 'admin-avis', name: 'Modération des avis', route: '/admin/reviews', role: 'Administrateur', desc: 'Avis des apprenants et signalements.', items: ['Suppression avec confirmation', 'Motifs des signalements'] },
      { slug: 'admin-audit', name: "Journal d'audit", route: '/admin/audit', role: 'Administrateur', desc: "Historique des actions administratives sensibles.", items: ['Type d\'action, auteur, élément concerné, détails et date'] },
    ],
  },
  {
    title: "8.5. Application mobile (Flutter)",
    pages: [
      { slug: 'mobile-connexion', name: 'Connexion', route: 'Écran AuthScreen', role: 'Tous', desc: "Connexion ou création de compte depuis le téléphone.", items: [] },
      { slug: 'mobile-catalogue', name: 'Catalogue', route: 'Écrans GuestCatalog / Discover', role: 'Visiteur ou étudiant', desc: "Découverte des cours.", items: [] },
      { slug: 'mobile-detail-cours', name: "Détail d'un cours", route: 'Écran CourseDetail', role: 'Étudiant', desc: "Programme, avis et inscription.", items: [] },
      { slug: 'mobile-lecture', name: "Lecture d'un module", route: 'Écran ModulePlayer', role: 'Étudiant', desc: "Lecture du contenu et de la vidéo d'un module, avec le bouton « Marquer comme terminée ». La capture montre un module sans vidéo (« La vidéo de cette leçon n'est pas encore disponible »).", items: [] },
      { slug: 'mobile-test', name: 'Test (QCM)', route: 'Écran Quiz', role: 'Étudiant', desc: "Passage du test et résultat.", items: [] },
      { slug: 'mobile-activites', name: 'Activités', route: 'Écran Activities', role: 'Tout utilisateur connecté (création : instructeur)', desc: "Liste des activités ludiques avec filtres (Mes activités, Communauté, modèle) et bouton « Créer » pour les enseignants.", items: ['12 modèles, comme sur le site', 'Création en deux temps : choix du modèle puis saisie du contenu'] },
      { slug: 'mobile-activite-jeu', name: "Jouer une activité", route: 'Écran ActivityPlayer', role: 'Tout utilisateur connecté', desc: "Exemple : « Trier par groupe ». On touche un élément puis son groupe, puis « Vérifier ».", items: ['Correction en vert ou rouge et score', 'Modifier et supprimer, réservés à l\'auteur'] },
      { slug: 'mobile-progression', name: 'Progression', route: 'Écran Learning', role: 'Étudiant', desc: "Suivi des cours en cours.", items: [] },
      { slug: 'mobile-notifications', name: 'Notifications', route: 'Écran Notifications', role: 'Étudiant', desc: "Notifications avec réception en temps réel.", items: [] },
      { slug: 'mobile-instructeur', name: 'Espace instructeur', route: 'Écran InstructorDashboard', role: 'Instructeur', desc: "Création et suivi des cours depuis le mobile.", items: [] },
      { slug: 'mobile-admin', name: 'Espace administrateur', route: 'Écran AdminDashboard', role: 'Administrateur', desc: "Validation des cours, utilisateurs, avis et audit.", items: [] },
    ],
  },
];

// ---------------------------------------------------------------- 9 limites, 10 conclusion
export const limits = [
  ['Paiement en ligne', "Stripe n'est pas configuré : un cours payant répond « paiement indisponible ». Les factures et remboursements ne sont pas développés. Le catalogue actuel est entièrement gratuit."],
  ['Assistant IA', "Il nécessite une clé d'un service d'intelligence artificielle, non configurée sur la démonstration."],
  ['Plan gratuit limité', "L'idée d'un plan « gratuit » limité aux premiers modules est affichée dans l'interface mais n'est pas appliquée : le plan Free est donc réservé aux cours gratuits."],
  ['Vidéo et médias', "Pas de transcodage adaptatif (HLS/DASH), de CDN ni d'URL temporaires signées pour les médias."],
  ['Supervision', "Prometheus, Grafana et Loki sont fournis mais non déployés sur le serveur ; pas d'alertes réelles ni de copie des sauvegardes hors du serveur."],
  ['Mobile : contenu des leçons', "Le texte des leçons contenant du HTML (comme dans les cours de français importés) s'affiche avec ses balises brutes dans l'application mobile, alors que le site le met en forme. Défaut constaté sur l'émulateur, non corrigé."],
  ['Mobile', "Application Android signée avec la clé de débogage (suffisant pour une démonstration), pas de version iOS, écrans non testés sur un appareil lors de la recette. L'application mobile ne gère pas encore les exercices interactifs (glisser-déposer) du test d'un cours : ils ne sont disponibles que sur le site web (les activités ludiques, elles, sont disponibles sur mobile)."],
  ['Couverture de tests', "La couverture de code mesurée en novembre était de 51 %, pour un objectif de 80 % (surtout l'API et la partie BigData)."],
  ['Activités ludiques', "Les résultats des joueurs ne sont pas enregistrés (pas de classement ni de statistiques), les modèles « Pro » de Wordwall, les styles visuels et la génération par IA ne sont pas repris. Sur le site, le glisser-déposer à la souris n'a pas été testé de façon automatique (seul le clic l'a été) ; sur mobile, les activités se jouent au toucher (on touche un élément puis sa destination), sans glisser, et ont été vérifiées sur un émulateur Android (liste, jeux « Trier par groupe », « Roue » et « Ouvrir la boîte », création, suppression) et par des tests automatiques, mais pas sur un téléphone réel ; les 12 jeux n'ont pas tous été rejoués à l'écran de l'émulateur."],
  ['Nom de domaine', "Le site utilise le nom fourni par l'hébergeur (srv2324033.hstgr.cloud). Un domaine personnalisé reste à acquérir."],
  ['Haute disponibilité', "Un seul serveur héberge toute la pile : pas de redondance."],
  ['Interface', "Quelques défauts d'affichage mineurs : options du QCM serrées sur une ligne, marge du certificat, message de succès conservé d'un onglet à l'autre."],
  ['Contenu pédagogique', "Les cours de langues (l'allemand surtout) n'ont pas été relus par un locuteur natif."],
];

export const perspectives = [
  "Enregistrer les résultats des activités ludiques (scores, classement, statistiques pour l'enseignant), les rattacher à un cours et ajouter d'autres modèles (mots croisés, vrai ou faux, mots mêlés).",
  "Prendre en charge les exercices interactifs dans l'application mobile et ajouter d'autres types (réponse courte, vrai ou faux, exercices par module).",
  "Configurer Stripe puis développer les factures et les remboursements.",
  "Appliquer un vrai plan gratuit limité aux premiers modules, ou le retirer de l'interface.",
  "Déployer la supervision (Prometheus, Grafana, Loki) avec des alertes réelles et copier les sauvegardes hors du serveur.",
  "Publier l'application mobile : signature de production, version iOS, tests sur appareils.",
  "Atteindre 80 % de couverture de tests, en priorité sur les contrôleurs de l'API.",
  "Ajouter un transcodage vidéo adaptatif et un CDN.",
  "Acquérir un nom de domaine personnalisé.",
];

export const conclusion = [
  "EduPlatform répond à l'objectif fixé : centraliser dans un seul espace, accessible sur le web et sur mobile, les cours, les évaluations, le suivi de progression et la supervision. La plateforme est déployée en production avec HTTPS, sauvegardes et déploiement scripté, et ses trois profils ont été vérifiés de bout en bout.",
  "La recette finale a montré l'intérêt de tester à plusieurs niveaux : les scénarios automatiques et les parcours en interface ont révélé des défauts que la lecture du code n'avait pas fait apparaître, notamment des failles de contrôle d'accès, qui ont été corrigées et revérifiées avant la soutenance.",
  "Ce projet a permis de mettre en œuvre un large éventail de compétences : développement web et mobile, bases de données relationnelles et NoSQL, architecture orientée événements, sécurité, conteneurisation, intégration continue, déploiement et tests. Les limites identifiées donnent une feuille de route claire pour les évolutions futures.",
];

// ---------------------------------------------------------------- annexes
export const glossary = [
  ['API REST', "Interface de programmation qui expose des ressources par des adresses HTTP (GET, POST, PUT, DELETE)."],
  ['JWT', "JSON Web Token : jeton signé qui prouve l'identité et le rôle d'un utilisateur sans consulter la base à chaque requête."],
  ['Jeton de rafraîchissement', "Jeton à longue durée qui permet d'obtenir un nouveau jeton d'accès ; il est renouvelé à chaque utilisation (rotation)."],
  ['RBAC', "Contrôle d'accès par rôles : chaque route est réservée à un ou plusieurs rôles (étudiant, instructeur, administrateur)."],
  ['CI/CD', "Intégration continue et livraison continue : compilation, tests et déploiement automatisés à chaque modification."],
  ['Conteneur', "Environnement isolé qui embarque une application et ses dépendances ; plus léger qu'une machine virtuelle."],
  ['Reverse proxy', "Serveur placé devant les applications : reçoit le trafic, gère le HTTPS et le répartit entre les services."],
  ['HSTS', "En-tête qui oblige le navigateur à n'utiliser que HTTPS pour le site."],
  ['XSS', "Attaque qui injecte du code dans une page ; évitée ici en assainissant le HTML des contenus."],
  ['ORM', "Mappeur objet-relationnel : relie les objets du code aux tables de la base (Entity Framework Core)."],
  ['SignalR', "Technologie de communication temps réel entre serveur et clients (notifications)."],
  ['QCM', "Questionnaire à choix multiples."],
];

export const commands = [
  ['Lancer la pile en local', 'docker compose up -d'],
  ['Déployer sur le serveur', 'bash scripts/deploy/deploy.sh'],
  ['Sauvegarder les données', 'bash scripts/ops/backup.sh'],
  ['Rejouer les scénarios n°1', 'node scripts/e2e/functional-scenarios.mjs'],
  ['Rejouer les scénarios n°2', 'node scripts/e2e/functional-scenarios-extra.mjs'],
  ["Construire l'APK mobile", 'flutter build apk --release --dart-define=API_BASE_URL=https://srv2324033.hstgr.cloud/api'],
  ['Régénérer le rapport', 'node docs/rapport/build_report.mjs'],
];
