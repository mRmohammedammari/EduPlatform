# Statut de la Roadmap - EduPlatform

**Derniere mise a jour : 2026-10-04**
**Methode :** relecture du code, des tests et de la CI (et non des cases cochees precedentes).
Le document precedent, date du 2026-09-18, sous-estimait fortement l'avancement reel.

---

## Vue d'ensemble

| Phase | Avancement | Statut |
|-------|-----------|--------|
| 1. Fondations et securite | 100 % | Terminee |
| 2. Authentification client Blazor | 100 % | Terminee |
| 3. Completion interface web | 100 % | Terminee |
| 4. Fonctionnalites avancees | 85 % | En cours |
| 5. Tests et qualite | 85 % | En cours |
| 6. DevOps et deploiement | 95 % | Hebergement VPS outille et repete en local; serveur et domaine a choisir |
| 7. Monitoring et observabilite | 90 % | En cours |
| 8. Monetisation | 55 % | Stripe optionnel, validation compte reel restante |
| 9. Pedagogie avancee | 0 % | Optionnelle |
| 10. Optimisations et performance | 25 % | A venir |
| 11. Mobile (Flutter) | 90 % | Tous les roles livres; signature de prod, iOS et tests appareils restants |

**Progression globale (phases 1 a 7, perimetre MVP) : environ 90 % (estimation).**

---

## Phase 1 - Fondations et securite : 100 %

Livre : `.gitignore`, `appsettings.template.json`, `.env.example`, secrets hors du depot,
scripts d'initialisation Cassandra / Kafka / SQL Server, `init-platform.ps1`, backup/restore,
4 migrations EF appliquees, docker-compose complet avec healthchecks, 11 guides de documentation.

---

## Phase 2 - Authentification client Blazor : 100 %

Livre : `AuthStateService`, JWT + refresh token rotatif (table `RefreshTokens`, 30 jours),
rafraichissement silencieux, `CreateAuthorizedClient`, gestion 401/403 avec redirection,
protection par role (Student / Instructor / Admin), « se souvenir de moi », revocation au logout.

---

## Phase 3 - Completion interface web : 100 %

21 pages Razor livrees. Etudiant : profil, progression avec badges, QCM avec revision,
chat IA, recommandations, notifications, certificat. Instructeur : dashboard, analytics,
CRUD cours/modules/QCM, upload thumbnail et video, previsualisation, gestion des inscrits.
Admin : dashboard, utilisateurs et roles, workflow d'approbation, categories, moderation des avis,
export CSV.

8 composants partages : `CourseCard`, `LoadingState`, `AlertMessage`, `StarRating`, `SearchBar`,
`Modal`, `Toast`, `Pagination`.

Lot UI 1-4 livre depuis le premier audit : vignettes et notes sur les cartes, categories dynamiques,
recherche/tri et filtres partageables par URL, pagination SQL serveur, footer global, SEO/Open Graph, accueil
personnalise, programme public, sanitisation HTML, lecteur avec reprise/progression a 90 %,
controles de vitesse/saut, YouTube nocookie et responsive de l'espace d'apprentissage.
Pages legales, audits Axe/Lighthouse, pre-requis, ressources et suivi de feedback sont livres.

---

## Phase 4 - Fonctionnalites avancees : 70 %

### Livre

- Upload de thumbnail (jpg/png/webp) et de video de module (mp4/webm/ogg, 100 Mo max) avec validation
- Lecteur video HTML5 pour les fichiers heberges, iframe pour YouTube
- Notifications in-app : table, service, page dediee, marquage lu/non-lu
- Certificat de reussite consultable en ligne
- Avis apprenants : note, commentaire, moyenne, affichage sur le detail du cours
- Moderation : liste admin paginee, suppression avec confirmation, signalement motive, historique
- Progression persistante par module : reprise de lecture et completion automatique a 90 %
- Inscription Free
- Checkout Stripe optionnel, statut Pending jusqu'a confirmation serveur ou webhook signe

### Reste a faire

- [x] Stockage objet S3-compatible RustFS, bucket dedie; lecture publique limitee aux medias publies
- [ ] CDN, URLs temporaires/signees et strategie de sauvegarde du stockage objet
- [ ] Transcodage video et streaming adaptatif (HLS/DASH)
- [x] Sous-titres VTT par module avec upload instructeur et piste de lecture
- [x] Certificat au format PDF telechargeable + URL de verification publique
- [x] QR code SVG integre au certificat et lie a la verification publique
- [x] Notifications temps reel (SignalR)
- [x] Ressources telechargeables par cours (PDF, code source)
- [x] Distribution des notes (barres 5/4/3/2/1) et analytics de feedback instructeur

---

## Phase 5 - Tests et qualite : 80 %

### Livre

- 57 tests automatises (xUnit + EF InMemory + WebApplicationFactory) : `AuthServiceTests`, `PaymentGatewayTests`,
  `CourseMediaValidatorTests`, `ReviewsControllerTests`, `AdminReviewsControllerTests`
- Couverture de code mesuree par Coverlet, rapport HTML publie en artefact CI,
  seuil-cliquet applique dans le workflow
- E2E Playwright `smoke-tests.mjs` : catalogue public, recherche, filtres, detail,
      contrat de pagination serveur, parcours etudiant, instructeur et admin, cycle creation/archivage/suppression
- E2E Playwright `publication-moderation.mjs` : brouillon -> rejet motive -> approbation
      -> publication -> inscription Free -> QCM/resultat Cassandra -> analytics/certificat
      -> avis/signalement/moderation -> depublication, avec nettoyage SQL et Cassandra
- Les deux suites E2E tournent en CI contre une stack Docker ephemere
- Le smoke E2E couvre maintenant analytics/audit admin, export personnel et preferences de notifications
- Audit Axe WCAG 2.1 A/AA automatise en CI sur accueil, catalogue, detail, progression, espace instructeur, dashboard admin, gestion utilisateurs et moderation admin; bloque les violations serious/critical
- Lighthouse CI sur accueil/catalogue avec rapports archives comme artefacts
- Test HTTP `WebApplicationFactory` sur health, metrics, headers securite, trace ID et rejet webhook Stripe non signe

### Etat de la couverture (2026-09-29)

| Assembly | Lignes |
|----------|--------|
| EduPlatform.Core | 96,1 % |
| EduPlatform.Data | 66,0 % |
| EduPlatform.API | 7,5 % |
| EduPlatform.BigData | 0 % |
| **Global** | **47,1 %** (branches 25,0 %, mesure historique du 2026-09-29) |

### Reste a faire

- [ ] Atteindre l'objectif de 80 % : l'essentiel de l'ecart porte sur les controllers
      `EduPlatform.API` (Courses, Admin, Progress, Tests, Certificates, Chatbot) et sur
      `EduPlatform.BigData` (producers/consumers Kafka, analytics)
- [ ] Tests des repositories Cassandra et du `CacheService`
- [ ] Etendre les tests `WebApplicationFactory` aux flux authentifies et aux paiements
- [ ] Actualiser la mesure de couverture apres les tests recents; viser 80 %

---

## Phase 6 - DevOps et deploiement : 85 %

### Livre

- Pipeline GitHub Actions : restore, build Release, tests unitaires avec couverture et seuil,
  rapport de couverture en artefact, validation `docker compose config`, build des images
  API et Web, stack ephemere + suites E2E
- `Dockerfile.api`, `Dockerfile.web`, `docker-compose.yml` complet (SQL Server, Cassandra,
  Kafka, Zookeeper, Redis, API, Web, nginx)
- Kafka : listeners distincts hote/interne Docker, volume persistant nomme et consumer API
- Readiness API Compose sur `/health/details`; liveness ASP.NET sur `/health`
- Reverse proxy nginx avec TLS, redirection HTTP -> HTTPS, `X-Forwarded-*`, HSTS hors Development
- Profil de stockage objet RustFS, profil monitoring Grafana/Prometheus/Loki/Promtail/Alertmanager
- FFmpeg present dans l'image API (worker HLS/DASH non implemente)
- Migrations appliquees au deploiement, scripts de sauvegarde et restauration

### Reste a faire

- [x] Outillage d'hebergement VPS : surcouche `docker-compose.prod.yml`, nginx Let's Encrypt,
      provisionnement, deploiement, sauvegarde/restauration testees de bout en bout en local
      ([VPS_DEPLOYMENT.md](VPS_DEPLOYMENT.md))
- [ ] Choisir le VPS et le nom de domaine, puis derouler le runbook (certificat reconnu)
- [x] Ports 5053 et 5297 : lies a 127.0.0.1 uniquement; seul nginx est public en production
- [ ] Publication des images vers un registre (optionnel : le VPS construit les images)

Procedure detaillee : [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md).

---

## Phase 7 - Monitoring et observabilite : 90 %

### Livre

- Healthchecks Docker SQL Server, Cassandra, Redis, Kafka, API readiness et Web
- `/health/details` verifie SQL par `CanConnectAsync`, Cassandra/Redis/Kafka par TCP
- Logs structures avec correlation par `SessionId`
- `scripts/monitor-health.ps1` avec alertes webhook optionnelles
- Endpoint `/metrics` compatible Prometheus avec compteurs HTTP de base
- Profil Compose Prometheus/Grafana avec datasource et dashboard API provisionnes
- Regles Prometheus et routage Alertmanager webhook
- Agregation des fichiers API/Web avec Loki/Promtail
- Tracing `ActivitySource` et exporter OTLP optionnel configure par endpoint
- CI valide les profils Compose, Prometheus et Promtail

### Reste a faire

- [ ] Configurer un webhook Alertmanager reel
- [ ] Deployer un collecteur OTLP (Tempo/Jaeger) et verifier une trace end-to-end
- [ ] Ajouter des alertes metier et dashboards operationnels supplementaires

---

## Phase 8 - Monetisation : 55 %

Gateway Stripe optionnel, checkout heberge, inscriptions Pending, confirmation serveur,
webhook signe avec controles montant/devise/idempotence. Le mode Demo reste le defaut.
Reste a valider avec des cles Stripe de test, configurer le webhook reel, persister les paiements
independamment des inscriptions et traiter remboursements/factures avant production.

---

## Phase 10 - Optimisations et performance : 45 %

### Livre

- Cache Redis (cours, listes, statistiques) avec invalidation ciblee
- Pagination SQL serveur du catalogue avec recherche, filtres, tri et nombre total de resultats
- Rate limiting global par adresse IP avec réponse 429 et en-tête `Retry-After`

### Reste a faire

- [ ] Finir l'optimisation des requetes EF restantes et mesurer les requetes lentes
- [ ] Decoupage de `app.css` (2188 lignes), lazy loading des images, mode sombre

---

## Phase 11 - Mobile (Flutter) : 90 %

Perimetre decide le 2026-12-21 : tous les roles (etudiant, instructeur, admin).

Livre : parcours etudiant complet (catalogue, recommandations, inscription, video, progression, QCM,
avis, certificat, ressources, assistant IA, notifications temps reel SignalR), espace instructeur
(cours, modules, medias, QCM, ressources, prerequis, apprenants, analytics) et espace admin
(validation, utilisateurs, categories, moderation, audit, export CSV). Identite `com.eduplatform.mobile`,
icone, signature release configurable, build APK release en CI. Detail : [mobile README](../mobile/eduplatform_mobile/README.md).

Reste a faire : cle de signature de production et secrets CI, build iOS sur macOS, tests sur appareils
reels contre l'API deployee, paiement mobile une fois le fournisseur reel active.
Detail : [SECURITY_AND_FEATURE_CHECKLIST.md](SECURITY_AND_FEATURE_CHECKLIST.md#3-mobile-feature-parity).

---

## Problemes connus

| # | Probleme restant | Gravite |
|---|----------|---------|
| 1 | Anciennes installations Cassandra peuvent avoir `test_results` avec une cle incompatible; migration export/import a planifier avant upgrade | Elevee pour ces bases |
| 2 | Couverture mesuree a 51,1 % le 2026-11-14 (API 30,8 %, BigData 0 %), objectif 80 % | Moyenne |
| 3 | Pages legales presentes; faire valider le contenu par un conseil avant ouverture publique | Moyenne |
| 4 | Le health readiness teste la connectivite TCP mais pas une lecture/ecriture applicative Cassandra/Redis/Kafka | Moyenne |
| 5 | TLS de developpement auto-signe et ports API/Web exposes par Compose; configuration de production requise | Elevee en production |
| 6 | Stripe n'a pas ete valide avec un compte/cles reelles; webhook reel a configurer | Bloquant uniquement si la monetisation est activee |

Analyse complete et plan de correction : [IMPROVEMENTS.md](IMPROVEMENTS.md).

---

## Prochaines actions recommandees

1. **Paiement** : tester Stripe en mode test, configurer le webhook Stripe reel et factures/remboursements.
2. **Medias** : CDN/URLs temporaires, sauvegardes RustFS et pipeline worker HLS/DASH.
3. **Qualite** : recalculer la couverture, viser 80 %, et completer tests Cassandra/Redis/RustFS.
4. **Production** : TLS d'autorite reconnue, fermer ports 5053/5297, publier images et deployer.
5. **Observabilite** : relier Alertmanager a un webhook et OTLP a Tempo/Jaeger.
