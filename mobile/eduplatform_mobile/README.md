# EduPlatform Mobile

Client Flutter de l'API EduPlatform pour les trois roles : etudiant, instructeur et administrateur.
Identifiant d'application : `com.eduplatform.mobile` (Android et iOS).

## Fonctionnalites

### Etudiant

- Connexion et creation de compte via `/api/auth` avec stockage securise des jetons et renouvellement de session.
- Catalogue pagine avec recherche et categories (`/api/courses/paged`, `/api/courses/categories`) et recommandations personnalisees (`/api/recommendations`).
- Fiche cours, programme et avis : lecture, note/commentaire et signalement (`/api/reviews`).
- Inscription aux cours gratuits et suivi des cours inscrits (`/api/progress/enroll`, `/api/progress/enrollments`).
- Lecture des videos, reprise de position et validation des modules (`/api/progress/course/{id}/modules`, `/api/progress/module`).
- QCM avec correction et nouvelle tentative (`/api/tests/{courseId}`), certificat consultable, PDF et lien de verification (`/api/certificates`).
- Ressources telechargeables (`/api/courses/{id}/resources`) et assistant IA par cours (`/api/chatbot`).
- Notifications en temps reel via SignalR (`/hubs/notifications`), liste, badge et preference (`/api/notifications`).
- Synchronisation du temps d'etude (`/api/progress/log`).

### Instructeur (onglet « Enseigner », aussi visible par les administrateurs)

- Tableau de bord et statistiques (`/api/courses/mine`, `/api/courses/instructor-analytics`).
- Creation/modification de cours, vignette, soumission a validation, publication, depublication, archivage, restauration.
- Modules : creation, modification, suppression, import video (mp4/webm/ogg) et sous-titres VTT.
- Prerequis, questions du QCM et statistiques du test, ressources (import/suppression).
- Apprenants inscrits, progression, message individuel et distribution des notes.

### Administrateur (onglet « Admin »)

- Vue d'ensemble et analytics, validation/refus motive des cours en attente.
- Utilisateurs : changement de role, suspension, reactivation.
- Tous les cours (dont suppression definitive des cours archives), categories, moderation des avis signales.
- Journal d'audit, export CSV du rapport des cours, entrainement du modele de recommandations.

Le paiement des cours payants n'est pas implemente sur mobile. L'application signale que ce parcours doit etre termine depuis la plateforme web.

## Prerequis et lancement

Installer Flutter (SDK 3.3 ou plus recent), puis depuis ce dossier:

```powershell
flutter create --platforms=android,ios .
flutter pub get
```

`flutter create` genere les projets natifs Android et iOS manquants sans remplacer les fichiers `lib/` et `pubspec.yaml` de ce client.

Configurer `API_BASE_URL` avec le suffixe `/api`. Depuis un emulateur Android, Docker est accessible via `10.0.2.2`:

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5053/api
```

Le compose expose l'API sur `http://localhost:5053/api` depuis Windows. Pour un telephone physique, remplacer `10.0.2.2` par l'adresse IP LAN du PC et autoriser le port 5053 dans le pare-feu. Le manifeste Android Debug autorise HTTP uniquement pour le developpement local; les builds Release doivent utiliser HTTPS avec un certificat approuve.

## Production

Construire les paquets avec une URL d'API de production:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://api.eduplatform.com/api
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.eduplatform.com/api
flutter build ios --release --dart-define=API_BASE_URL=https://api.eduplatform.com/api
```

### Signature Android

Creer une cle une seule fois et la conserver hors du depot (gestionnaire de secrets) :

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\eduplatform-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias eduplatform
```

Puis creer `android/key.properties` (ignore par git) :

```properties
storeFile=C:\\Users\\<vous>\\eduplatform-release.jks
storePassword=...
keyAlias=eduplatform
keyPassword=...
```

Sans ce fichier ni les variables `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`
et `ANDROID_KEY_PASSWORD`, le build release est signe avec la cle de debug et ne peut pas etre publie.
En CI, renseigner les secrets GitHub `ANDROID_KEYSTORE_BASE64` (fichier `.jks` encode en base64),
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` et, si besoin, la variable
`MOBILE_API_BASE_URL`. L'APK release est publie comme artefact du job `mobile`.

La version vient de `version:` dans `pubspec.yaml` (`nom+code`) ; incrementer le code a chaque publication.
L'icone se regenere avec `flutter pub run flutter_launcher_icons` depuis `assets/icon/`.

La compilation iOS et la signature de l'application doivent etre faites sur macOS avec Xcode. Depuis Windows, construire l'APK Android avec la premiere commande.