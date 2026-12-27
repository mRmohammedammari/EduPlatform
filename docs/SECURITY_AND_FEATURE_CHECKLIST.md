# Security and Feature Checklist

Updated: 2026-12-21

Rule: `[x]` means verified in this repository or local validation environment. `[ ]` means still open.

## 1. Finish SQL Server to PostgreSQL migration

- [x] Add Npgsql EF Core provider and a PostgreSQL-specific migration assembly while preserving SQL Server migrations for rollback.
- [x] Make PostgreSQL the default provider for the Docker API; keep its host port bound to localhost only.
- [x] Generate and apply the initial PostgreSQL schema.
- [x] Add a one-time migration utility that reads SQL Server, refuses a non-empty PostgreSQL target, checks case-insensitive duplicate emails, and copies inside one PostgreSQL transaction.
- [x] Copy relational data locally: Users 4, Courses 19, Modules 56, Enrollments 16, Questions 83, Notifications 67, RefreshTokens 456, Reviews 1, and remaining relational tables.
- [x] Keep the SQL Server source and data volume intact for rollback.
- [x] Validate PostgreSQL API health, catalogue, search/suggestions, course detail, registration, case-insensitive login, free enrollment, and module progress.
- [x] Run the .NET test suite after the provider changes: 57/57 passing.
- [x] Run `scripts/postgres-migration/migrate.ps1 -VerifyOnly`: all 14 row counts and primary-key sets match, all 13 modeled foreign keys have zero orphans, and normalized email values match.
- [x] Investigate the 29 orphan `Questions.CourseId` values: 29 rows across 25 missing course IDs exist identically in both databases; no rows were deleted.
- [x] Decide whether to retain, archive, or delete those orphan questions: **retain** as-is (data-owner decision of 2026-12-21). They are invisible to students because no course references them.
- [x] Compare row counts, MIN/MAX, and non-null counts for all 11 relational DateTime columns; values match within one microsecond under the UTC conversion.
- [x] Include media files in the migration: `scripts/ops/backup.sh` archives the API uploads volume (6 files) and Data Protection keys; `restore.sh` restores them and nginx now proxies `/uploads/` to the API.
- [x] Decide whether Cassandra activity history and test results must be retained: **retain** (decision of 2026-12-21; test results back certificates).
- [x] Build and verify the Cassandra migration path: schema (`DESCRIBE KEYSPACE`) plus per-table CSV export/import with row-count checks; verified locally (test_results 24, user_activities 74, chatbot_sessions 1) and a certificate verified through `/api/certificates/verify` after a full restore.
- [ ] Run the migration on the VPS (`restore.sh` with the 2026-12-21 export) and repeat the certificate check there.
- [x] Take a verified SQL Server backup (`sqlserver.bak`, `RESTORE VERIFYONLY`) and a PostgreSQL backup; restore test passed (scratch database 15 tables / 720 rows, scratch Cassandra keyspace) and a full restore drill passed on the local stack.
- [x] Stop starting SQL Server by default: it is now behind the `sqlserver` Compose profile with its data volume preserved for rollback.
- [ ] Agree the rollback period (default proposal: 30 days), keep the SQL Server export and volume through it, and only then remove the SQL Server Compose service, provider package, connection string, and credentials.

## 1b. Hosting (decision of 2026-12-21: Linux VPS with Docker Compose)

Runbook: [VPS_DEPLOYMENT.md](VPS_DEPLOYMENT.md).

- [x] Production Compose overlay (`docker-compose.prod.yml`): only nginx public, restart policies, Cassandra/Kafka heap limits, persistent Redis, certbot renewal; validated in CI.
- [x] Production nginx (`nginx/prod/default.conf.template`): Let's Encrypt webroot, HTTP→HTTPS, single HSTS header, WebSocket, `/uploads/`, `/hubs/`; `nginx -t` runs in CI.
- [x] Scripts: `provision-vps.sh` (Docker, UFW 22/80/443, deploy user, SSH keys only, unattended upgrades, fail2ban, swap, backup cron), `init-letsencrypt.sh`, `deploy.sh`, `backup.sh`, `restore-test.sh`, `restore.sh`; shellcheck runs in CI. Bootstrap, deploy, smoke tests, backup, restore test, and restore were executed end to end on a local production-like stack.
- [x] Fix stack reliability issues found during the rehearsal: ZooKeeper data is now persisted (Kafka cluster-ID mismatch), Kafka gets a 60 s stop grace period (stale broker registration), and dynamic container IPs exclude nginx's trusted proxy address.
- [ ] Choose the VPS provider/size and register a domain name (required for a trusted TLS certificate). Recommended free option: Oracle Cloud Always Free (ARM A1, 2 OCPU / 12 GB) + DuckDNS, documented in the runbook; `provision-vps.sh --oracle` handles the Oracle iptables firewall and SSH key layout.
- [ ] Provision the VPS and run the runbook; store `.env.production` secrets in a password manager/vault.
- [ ] Configure an off-site backup target (`BACKUP_RCLONE_REMOTE`).
- [ ] Run the production-like regression (E2E suites) against the VPS before opening access.

## 2. Security gates

- [x] Upgrade from .NET 8 to .NET 10 LTS; project targets, Docker images, and CI use .NET 10. Release build passes, all 75 tests pass, and the NuGet vulnerability audit is clean.
- [x] Patch CVE-2026-128145 (GHSA-jhxf-6qff-p2jg, .NET JSON/CBOR denial of service, published 2026-12-08): pin `Microsoft.Bcl.Cryptography` 10.0.16 in the API (was 10.0.2 via `Microsoft.IdentityModel.Tokens`); Docker runtime images already run 10.0.16. Release build has no NU1903 warning and 75/75 tests pass.
- [x] Add a shared login/register quota: 10 requests per minute per client IP, no queue, HTTP 429 with Retry-After: 60. HTTP tests verify invalid requests consume quota, switching endpoints cannot bypass it, and unrelated routes remain accessible.
- [x] Validate login/register input on the server: required fields, email format, and a six-character minimum registration password; invalid requests return HTTP 400 without creating users or refresh tokens. All 75 .NET tests pass.
- [x] Add Redis-backed temporary account lockout after 5 failed logins in 15 minutes; successful login resets the counter, keys use a keyed HMAC of the email, and Lua atomically increments/locks across API instances. Login fails closed with HTTP 503 when Redis is unavailable. Tests cover threshold, Retry-After, expiry, recovery, and concurrent increments.
- [ ] Run the Redis-backed lockout integration tests in CI against a real Redis service; current lockout behavior tests use a deterministic in-memory test double.
- [x] Reduce access-token lifetime from 24 hours to 15 minutes; JWT clock skew is 30 seconds. Blazor proactively refreshes 2 minutes before expiry, Flutter coalesces concurrent refreshes, the SignalR notification hub uses the rotated token on reconnect, and server-side refresh rotation is atomic, single-use, and stored as a SHA-256 hash. Logout revokes refresh tokens.
- [ ] Move browser refresh tokens out of local/session storage, define device/session inventory and family-wide revocation, and verify refresh behavior against real SQL Server and PostgreSQL instances. Previously issued plaintext tokens are converted when refreshed or logged out.
- [x] Make CORS origins configuration-driven; Development has local defaults, while non-Development requires exactly one configured origin. Docker Compose reads `CORS_ALLOWED_ORIGIN`; preflight tests allow that origin and reject others.
- [x] Bind every published Docker port to loopback by default. The production override exposes only Nginx on 80/443 via `NGINX_BIND_ADDRESS`; databases, cache, Kafka, Cassandra, API/Web and monitoring remain private. Compose checks pass for local and production profiles.
- [x] Trust forwarded headers only from configured proxy IPs; the Docker Nginx proxy has a static private IP and direct/unidentified clients have their forwarded headers stripped. An integration test confirms forged `X-Forwarded-For` cannot evade the login quota.
- [ ] Replace development/self-signed TLS with a trusted certificate and verify secure cookies, HSTS, and media `PublicBaseUrl` in the production deployment.
- [ ] Store production secrets in a managed secret store; never commit `.env`, private keys, payment secrets, or production connection strings.
- [ ] Review file upload controls, media authorization, resource downloads, and backup/restore protections.
- [ ] Run a security review of authorization for student, instructor, and admin endpoints and verify audit coverage for sensitive changes.
- [ ] If payments are enabled, replace the Demo gateway with the supported live provider; verify signed webhook replay/idempotency and refunds.

## 3. Mobile feature parity

- [x] Flutter login/register, secure token storage, guest catalogue, search/categories, public course detail, free enrollment, video playback, and progress sync.
- [x] Add quiz-taking, answer submission, results with correction, and retake behavior (`QuizScreen`; widget test covers submit, correction, and retake).
- [x] Add course reviews (list, average, write/update for enrolled students) and review reporting; admins moderate reported reviews from the mobile Admin tab or the web admin.
- [x] Add certificates: in-app view, authenticated PDF download opened with the OS viewer, and copy of the public verification link.
- [x] Add protected course resources list and authenticated downloads.
- [x] Add notifications (list, unread badge, mark read/all read) and the user notification preference toggle.
- [x] Receive notifications in real time on mobile through the SignalR hub (`/hubs/notifications`): badge and snackbar update live, tokens are refreshed before (re)connecting, and reconnection retries indefinitely. Not yet verified against a running API/device.
- [x] Decide the mobile scope: all roles (student, instructor, admin) — decision of 2026-12-21.
- [x] Add instructor workflows on mobile ("Enseigner" tab): dashboard and analytics, course create/edit, thumbnail, submit/publish/unpublish/archive/restore, modules with video and VTT uploads, prerequisites, quiz question management and analytics, resources upload/delete, enrolled students with direct messages, and rating distribution.
- [x] Add admin workflows on mobile ("Admin" tab): overview and analytics, course approval/rejection with reason, users (role, suspend, reactivate), all courses including permanent deletion of archived courses, categories, reported-review moderation, audit log, CSV export, and recommender training.
- [x] Add chatbot (per-course assistant with history) and personalised recommendations on the discover tab.
- [ ] Implement a real mobile payment flow only after the backend live payment provider is configured; never collect card details directly.
- [x] Replace the generated Android application ID, launcher icon, and display name: `com.eduplatform.mobile` on Android and iOS, label "EduPlatform", generated icons. Release signing reads `android/key.properties` or `ANDROID_KEYSTORE_*` variables; versioning comes from `pubspec.yaml`. A local release APK build succeeds (debug-key fallback when no keystore is provided).
- [ ] Create the production upload keystore, store it in the secret manager, and add the `ANDROID_KEYSTORE_*` GitHub secrets.
- [ ] Build and sign the iOS app on macOS/Xcode with an Apple developer account.
- [ ] Test release builds and the API HTTPS configuration on physical Android and iOS devices, including uploads, downloads, and SignalR against the deployed API.

## 4. Quality and release checks

- [x] `dotnet test EduPlatform.sln`: 57/57 passing after PostgreSQL changes.
- [x] `flutter analyze` and `flutter test` pass for the mobile client (13 tests: API client, realtime token, multipart uploads, role parsing, notification bell, quiz, question editor, and course approval).
- [x] Build the Docker API image with PostgreSQL support.
- [x] Update CI Compose jobs with a PostgreSQL test password.
- [ ] Add automated PostgreSQL integration tests to CI for auth, catalogue, enrollment, and progress persistence, plus Redis-backed login-lockout tests.
- [x] Add a Flutter Android release-build job to CI: the `mobile` job runs analyze, tests, and `flutter build apk --release`, signs with GitHub secrets when present, and uploads the APK artifact.
- [ ] Raise line coverage from the recorded 51.1% toward the 80% target; API and BigData coverage need the most work.
- [ ] Automate loading the course catalogue for clean dev/test databases and verify no demo data enters production.
- [ ] Complete a final regression run against a production-like PostgreSQL database before releasing mobile or web changes.