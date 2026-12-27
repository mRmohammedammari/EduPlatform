# Deploiement sur VPS (Docker Compose)

Decision du 2026-12-21 : EduPlatform est heberge sur un seul VPS Linux avec Docker Compose.
Tous les scripts cites ici ont ete executes de bout en bout sur une stack locale de type production
(certificat auto-signe, ports locaux) : bootstrap TLS, deploiement, tests de fumee, sauvegarde,
test de restauration et restauration complete.

## Architecture

```
Internet --443/80--> nginx (TLS Let's Encrypt, seul service public)
                      |-- /          -> web:8080  (Blazor Server)
                      |-- /api/      -> api:8080
                      |-- /uploads/  -> api:8080  (medias des cours)
                      |-- /hubs/     -> api:8080  (SignalR, notifications mobiles)
                      `-- /health    -> api:8080
Reseau Docker interne : postgres, cassandra, redis, kafka, zookeeper, certbot
```

PostgreSQL, Cassandra, Redis, Kafka, l'API et le Web restent lies a `127.0.0.1` ou au reseau
interne. SQL Server n'est pas deploye (profil `sqlserver`, reserve au retour arriere local).

| Fichier | Role |
|---|---|
| `docker-compose.prod.yml` | Surcouche production : redemarrage auto, heap Cassandra/Kafka, Redis persistant, nginx + certbot |
| `nginx/prod/default.conf.template` | Virtual host HTTPS (HSTS unique, WebSocket, medias, ACME) |
| `.env.production.example` | Variables a copier dans `.env.production` sur le serveur (jamais committe) |
| `scripts/deploy/provision-vps.sh` | Durcissement Ubuntu, Docker, pare-feu, swap, cron de sauvegarde |
| `scripts/deploy/init-letsencrypt.sh` | Premier certificat (Let's Encrypt, staging ou auto-signe) |
| `scripts/deploy/deploy.sh` | Mise a jour : pull, sauvegarde, build, demarrage, sante, tests de fumee |
| `scripts/ops/backup.sh` | Sauvegarde PostgreSQL + Cassandra + medias + cles Data Protection (+ SQL Server) |
| `scripts/ops/restore-test.sh` | Test de restauration non destructif (base et keyspace temporaires) |
| `scripts/ops/restore.sh` | Restauration complete avec verification des comptages |

## Dimensionnement conseille

4 vCPU, 8 Go RAM, 80 Go SSD (Cassandra, Kafka et deux applications .NET). Avec 4 Go, garder
`CASSANDRA_MAX_HEAP=1G` et le swap cree par le script de provisionnement.

## Option gratuite : Oracle Cloud Always Free + DuckDNS

Cout : 0 EUR/mois. Ressources Always Free (documentation Oracle, juin 2026) : VM ARM Ampere A1
jusqu'a 2 OCPU et 12 Go de RAM, 200 Go de volumes de blocs, 20 Go de stockage objet. Toutes les
images du projet existent en ARM64 (verifie : cp-kafka/cp-zookeeper 7.5.0, cassandra 4.1,
postgres 16, redis 7.2, nginx 1.27, certbot, .NET 10) ; les images API/Web se construisent
directement sur la VM.

Limites a connaitre : pas de garantie de service ; Oracle peut recuperer une instance Always Free
inactive (CPU, reseau **et** memoire sous 20 % au 95e percentile sur 7 jours) — la memoire de
Cassandra/Kafka/.NET depasse ce seuil, mais les sauvegardes hors site restent indispensables.
Passer le compte en *Pay As You Go* conserve la gratuite dans les limites Always Free et supprime
ce risque (carte debitee uniquement au-dela des limites).

### A. Compte et machine

1. Creer un compte sur cloud.oracle.com (carte demandee pour verification). La **region de
   rattachement est definitive** : en choisir une moins saturee (ex. Marseille, Madrid, Francfort).
2. *Compute > Instances > Create instance* :
   - Image : **Canonical Ubuntu 24.04** (aarch64) ;
   - Shape : **VM.Standard.A1.Flex**, 2 OCPU, 12 Go ;
   - Boot volume : 100 Go (reste dans les 200 Go gratuits) ;
   - Reseau : VCN par defaut, sous-reseau public, *Assign a public IPv4 address* ;
   - Cle SSH : televerser votre cle publique.
   En cas de « Out of host capacity », reessayer plus tard ou dans un autre *Availability Domain*.
3. *Networking > Virtual cloud networks > (VCN) > Security Lists > Default* : ajouter deux regles
   d'entree TCP depuis `0.0.0.0/0` pour les ports **80** et **443** (22 existe deja).

### B. Nom de domaine gratuit (DuckDNS)

1. Se connecter sur duckdns.org, creer un sous-domaine (ex. `eduplatform-xyz`) et y saisir l'IP
   publique de la VM. L'IP d'une instance Oracle ne change pas tant que l'instance existe.
2. Optionnel (si l'IP change un jour), mise a jour automatique dans la crontab de `deploy` :
   `*/30 * * * * curl -fsS "https://www.duckdns.org/update?domains=eduplatform-xyz&token=<token>&ip=" >/dev/null`
   (le jeton DuckDNS est un secret : ne pas le committer).

### C. Installation

```bash
ssh ubuntu@<ip-publique>
git clone <depot> /tmp/eduplatform
sudo bash /tmp/eduplatform/scripts/deploy/provision-vps.sh --oracle --user deploy --app-dir /opt/eduplatform
```

`--oracle` ouvre 80/443 dans iptables (`/etc/iptables/rules.v4`, avant la regle REJECT des images
Oracle, ou UFW est absent ou inefficace) au lieu d'activer UFW, puis enregistre les regles avant
l'installation de Docker. La cle SSH de `ubuntu` est copiee pour `deploy`. Ensuite, suivre les
etapes 2 a 5 ci-dessous en tant que `deploy` (`ssh deploy@<ip-publique>`), avec dans
`.env.production` :

```properties
DOMAIN=eduplatform-xyz.duckdns.org
CORS_ALLOWED_ORIGIN=https://eduplatform-xyz.duckdns.org
PUBLIC_BASE_URL=https://eduplatform-xyz.duckdns.org
CASSANDRA_MAX_HEAP=2G
CASSANDRA_HEAP_NEWSIZE=512M
BACKUP_RCLONE_REMOTE=oci:eduplatform-backups
```

Application mobile : `--dart-define=API_BASE_URL=https://eduplatform-xyz.duckdns.org/api`.

### D. Sauvegardes hors site dans le stockage objet Oracle (20 Go gratuits)

1. *Storage > Buckets > Create bucket* : `eduplatform-backups` (prive).
2. *Profil > My profile > Customer secret keys > Generate* : noter la cle d'acces et le secret.
3. Relever le *namespace* (*Tenancy details*) et l'identifiant de region (ex. `eu-marseille-1`).
4. Sur la VM, en tant que `deploy` : `rclone config` → nouveau remote `oci`, type **s3**,
   provider **Other**, cle et secret ci-dessus, region = identifiant de region, endpoint
   `https://<namespace>.compat.objectstorage.<region>.oraclecloud.com`.
5. Verifier : `rclone lsd oci:` puis lancer `bash scripts/ops/backup.sh` ; la sauvegarde est copiee
   dans `oci:eduplatform-backups/eduplatform-<horodatage>`.

Une sauvegarde complete pese environ 7 Mo aujourd'hui : 14 jours de retention restent tres en
dessous des 20 Go gratuits. Si la VM est perdue, recreer une instance (A, C) et restaurer avec
`rclone copy oci:eduplatform-backups/<dossier> /var/backups/eduplatform/<dossier>` puis `restore.sh`.

## 1. Provisionner le serveur (une fois, en root)

```bash
git clone <depot> /tmp/eduplatform
sudo bash /tmp/eduplatform/scripts/deploy/provision-vps.sh --user deploy --app-dir /opt/eduplatform
```

Le script installe Docker depuis le depot officiel, cree l'utilisateur `deploy` (cle SSH de
l'utilisateur qui lance `sudo`, sinon celle de root), n'ouvre que 22/80/443, active les mises a jour de securite, fail2ban, un swap de 4 Go,
la rotation des logs Docker et les taches cron (sauvegarde a 02:30, test de restauration le dimanche).
Si `deploy` a une cle SSH, la connexion par mot de passe et la connexion root sont desactivees :
verifier `ssh deploy@<ip>` dans un second terminal avant de fermer la session.

## 2. Configurer l'application (utilisateur `deploy`)

```bash
git clone <depot> /opt/eduplatform && cd /opt/eduplatform
cp .env.production.example .env.production && chmod 600 .env.production
openssl rand -base64 48   # a utiliser pour POSTGRES_PASSWORD et JWT_SECRET_KEY
```

Renseigner `DOMAIN`, `LETSENCRYPT_EMAIL`, `CORS_ALLOWED_ORIGIN=https://<domaine>`,
`PUBLIC_BASE_URL=https://<domaine>`, `POSTGRES_PASSWORD`, `JWT_SECRET_KEY` et, si besoin,
`OPENAI_API_KEY`. Conserver ces secrets dans un gestionnaire de mots de passe/coffre.
Pour un depot prive, ajouter une *deploy key* GitHub en lecture seule au serveur.

## 3. Certificat TLS et premier demarrage

- **Sans nom de domaine** (acces par IP, navigateur en avertissement) :
  `DOMAIN=<ip-du-vps>` puis `bash scripts/deploy/init-letsencrypt.sh --self-signed`.
- **Avec domaine** (enregistrement A/AAAA vers le VPS, port 80 ouvert) :
  `bash scripts/deploy/init-letsencrypt.sh --staging` pour valider, puis
  `bash scripts/deploy/init-letsencrypt.sh --force`.

Le renouvellement est automatique : `certbot renew` toutes les 12 h et rechargement de nginx
toutes les 6 h. En cas d'echec de validation, un certificat provisoire est remis en place pour que
nginx redemarre.

## 4. Migrer les donnees depuis le poste actuel

Sur le poste Windows (Git Bash requis, stack locale demarree) :

```powershell
docker compose --profile sqlserver up -d
& "C:\Program Files\Git\bin\bash.exe" scripts/ops/backup.sh --env-file .env --include-sqlserver --no-prune
& "C:\Program Files\Git\bin\bash.exe" scripts/ops/restore-test.sh backups/eduplatform-<horodatage>
```

Le dossier `backups/eduplatform-<horodatage>/` (ignore par git) contient des donnees personnelles
et les cles de chiffrement : le transferer uniquement par canal chiffre puis le supprimer du poste.

```powershell
scp -r backups/eduplatform-<horodatage> deploy@<vps>:/var/backups/eduplatform/
```

Sur le VPS (stack demarree a l'etape 3) :

```bash
bash scripts/ops/restore-test.sh /var/backups/eduplatform/eduplatform-<horodatage>
bash scripts/ops/restore.sh /var/backups/eduplatform/eduplatform-<horodatage> --yes
bash scripts/deploy/deploy.sh --no-pull --skip-backup
```

`restore.sh` verifie les empreintes SHA-256, remplace PostgreSQL, Cassandra (schema + donnees),
les medias et les cles Data Protection, compare chaque comptage avec la sauvegarde, puis redemarre
l'API et le Web. Les cles Data Protection conservees evitent d'invalider les donnees protegees.

Etat de reference verifie le 2026-12-21 : PostgreSQL 15 tables / 720 lignes ; Cassandra
`test_results` 24, `user_activities` 74, `chatbot_sessions` 1 ; 6 fichiers medias ; un certificat
verifie via `/api/certificates/verify/...` apres restauration.

## 5. Mises a jour

```bash
cd /opt/eduplatform && bash scripts/deploy/deploy.sh
```

Le script refuse de continuer si une variable obligatoire manque, sauvegarde avant de rebuilder,
relance la stack avec reessais (Kafka peut redemarrer une fois apres recreation), attend la sante
de l'API et du Web puis teste `/health`, le catalogue et la page d'accueil via nginx.

## 6. Sauvegardes et reprise

- Cron quotidien : `scripts/ops/backup.sh` vers `BACKUP_DIR` avec retention `BACKUP_RETENTION_DAYS`.
- Copie hors site : renseigner `BACKUP_RCLONE_REMOTE` (remote configure avec `rclone config`,
  par exemple un bucket S3/B2 chiffre). Sans copie hors site, une perte du VPS perd les sauvegardes.
- Cron hebdomadaire : `scripts/ops/restore-test.sh` sur la derniere sauvegarde ; surveiller
  `/var/log/eduplatform-backup.log`.
- Reprise : nouveau VPS (etapes 1 a 3) puis `restore.sh` sur la derniere sauvegarde.

## 7. Retour arriere et retrait de SQL Server

La sauvegarde de migration contient `sqlserver.bak` (verifie par `RESTORE VERIFYONLY`). Pendant la
periode de retour arriere convenue, conserver ce fichier et le volume local `eduplatform_sqlserver_data`
(`docker compose --profile sqlserver up -d sqlserver` pour le relancer). A l'issue de la periode,
supprimer le service `sqlserver`, le paquet `Microsoft.EntityFrameworkCore.SqlServer`, la chaine
`ConnectionStrings__SqlServer` et `SQLSERVER_SA_PASSWORD`.

## Controles apres mise en ligne

- `curl -I https://<domaine>/` : un seul en-tete `Strict-Transport-Security`.
- `https://<domaine>/uploads/...` sert les vignettes ; `/hubs/notifications` repond 401 sans jeton.
- Application mobile : `--dart-define=API_BASE_URL=https://<domaine>/api`.
- `docker compose ... ps` : tous les services `healthy` ; seuls 80/443 ecoutent sur `0.0.0.0`.
