# EduPlatform Mobile

Client Flutter pour les parcours apprenant de l'API EduPlatform.

## Fonctionnalites

- Connexion et creation de compte via `/api/auth` avec stockage securise des jetons et renouvellement de session.
- Catalogue pagine avec recherche et categories (`/api/courses/paged`, `/api/courses/categories`).
- Fiche cours et programme (`/api/courses/{id}`).
- Inscription aux cours gratuits et suivi des cours inscrits (`/api/progress/enroll`, `/api/progress/enrollments`).
- Lecture des videos, reprise de position et validation des modules (`/api/progress/course/{id}/modules`, `/api/progress/module`).
- Synchronisation du temps d'etude (`/api/progress/log`).
- Interface en francais, adaptee aux formats de telephone.

Le paiement des cours payants n'est pas implemente dans l'API mobile. L'application signale que ce parcours doit etre termine depuis la plateforme web.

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
flutter build apk --dart-define=API_BASE_URL=https://api.eduplatform.com/api
flutter build ios --dart-define=API_BASE_URL=https://api.eduplatform.com/api
```

La compilation iOS et la signature de l'application doivent etre faites sur macOS avec Xcode. Depuis Windows, construire l'APK Android avec la premiere commande.