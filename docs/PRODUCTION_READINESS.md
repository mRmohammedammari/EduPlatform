# Production Readiness

Procedure complete d'hebergement (VPS + Docker Compose, Let's Encrypt, sauvegardes, migration des
donnees) : [VPS_DEPLOYMENT.md](VPS_DEPLOYMENT.md). Les points ci-dessous restent valables pour tout
autre hebergement.

## HTTPS public

Statut : la production utilise `nginx/prod/default.conf.template` avec un certificat Let's Encrypt
obtenu par `scripts/deploy/init-letsencrypt.sh`. `nginx/nginx.conf` et son certificat auto-signe
restent reserves au developpement local.

1. Remplacer `nginx/certs/eduplatform.crt` et `eduplatform.key` par un certificat d'une autorite reconnue couvrant le domaine public; ne pas committer la cle privee.
2. Publier uniquement Nginx sur les ports 80/443 en configurant `NGINX_BIND_ADDRESS=0.0.0.0`, `NGINX_HTTP_PORT=80` et `NGINX_HTTPS_PORT=443`.
3. Definir `CORS_ALLOWED_ORIGIN` sur l'unique origine web HTTPS et `PUBLIC_BASE_URL` sur l'URL HTTPS publique de l'API.
4. Si MinIO est utilise, definir `STORAGE_S3_PUBLIC_BASE_URL` et `STORAGE_S3_USE_SSL=true` selon l'URL media publique.
5. Nginx redirige HTTP vers HTTPS. L'API et le Web activent HSTS hors Development; verifier les reponses via le proxy avec le certificat de production.
6. Le cookie de session defini dans `session.js` ajoute `Secure` en HTTPS et conserve `SameSite=Lax`.
7. Configurer `ForwardedHeaders__KnownProxies__0` avec l'IP exacte du reverse proxy. Compose utilise `172.30.20.2`; les en-tetes forwarded d'autres pairs sont ignores.
8. Ne pas exposer directement les ports internes; Compose lie les services a loopback et seul Nginx doit etre joignable depuis l'exterieur.

### Passage en production réelle

- Le certificat et sa cle privee sont des prerequis d'exploitation; le certificat actuel provient de `scripts/nginx/generate-dev-cert.ps1` et reste reserve au developpement.
- `PublicBaseUrl` et `STORAGE_S3_PUBLIC_BASE_URL` doivent etre des URL publiques joignables par les navigateurs, pas des noms de services Docker ni `localhost`.
- `EduPlatform.API/Program.cs` et `EduPlatform.Web/Program.cs` appliquent `UseForwardedHeaders` uniquement aux proxies configures et `UseHsts` hors environnement Development.

## Paiement réel

1. Choisir un fournisseur compatible avec le pays et la devise.
2. Créer un service `IPaymentGateway` côté API.
3. Créer une session de paiement côté serveur, sans recevoir ni stocker le numéro de carte.
4. Rediriger l'utilisateur vers la page hébergée du fournisseur.
5. Valider le paiement avec un webhook signé.
6. Rendre le webhook idempotent avec un identifiant de transaction unique.
7. Créer l'inscription uniquement après confirmation serveur.
8. Enregistrer transaction, montant, devise et statut dans une table dédiée.
9. Tester les scénarios succès, échec, annulation, remboursement et webhook répété.

Le paiement actuel reste volontairement simulé et ne doit pas être utilisé en production.
