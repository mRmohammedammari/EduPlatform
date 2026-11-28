# Security and Feature Checklist

Updated: 2026-11-28

Rule: `[x]` means verified in this repository or local validation environment. `[ ]` means still open. Hosting-provider selection is intentionally out of scope for this checklist.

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
- [ ] Decide whether to retain, archive, or delete those orphan questions; deletion requires an explicit data-owner decision.
- [x] Compare row counts, MIN/MAX, and non-null counts for all 11 relational DateTime columns; values match within one microsecond under the UTC conversion.
- [ ] Migrate or explicitly archive media files in the API upload volume; these files are not part of the relational database copy.
- [ ] Decide whether Cassandra activity history and test results must be retained, and plan a separate migration if required.
- [ ] Take a verified SQL Server backup and a PostgreSQL backup; perform a restore test before retiring the source.
- [ ] Keep SQL Server available through the agreed rollback period; only then remove the SQL Server Compose service, provider package, connection string, and credentials.

## 2. Security gates

- [x] Upgrade from .NET 8 to .NET 10 LTS; project targets, Docker images, and CI use .NET 10. Release build passes, all 75 tests pass, and the NuGet vulnerability audit is clean.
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
- [ ] Add quiz-taking, answer submission, results, and retake behavior.
- [ ] Add course reviews and review moderation/reporting flows where appropriate.
- [ ] Add certificates and verification/download flows.
- [ ] Add protected course resources and downloads.
- [ ] Add notifications and user notification preferences.
- [ ] Decide whether mobile is student-only; if full role parity is required, add instructor and admin workflows.
- [ ] Add chatbot and recommendations if these are part of the mobile product scope.
- [ ] Implement a real mobile payment flow only after the backend live payment provider is configured; never collect card details directly.
- [ ] Replace the generated Android application ID, launcher icon, and display name; configure signing and release versioning.
- [ ] Test release builds and the API HTTPS configuration on physical Android and iOS devices.

## 4. Quality and release checks

- [x] `dotnet test EduPlatform.sln`: 57/57 passing after PostgreSQL changes.
- [x] `flutter analyze` and `flutter test` pass for the mobile client.
- [x] Build the Docker API image with PostgreSQL support.
- [x] Update CI Compose jobs with a PostgreSQL test password.
- [ ] Add automated PostgreSQL integration tests to CI for auth, catalogue, enrollment, and progress persistence, plus Redis-backed login-lockout tests.
- [ ] Add Flutter analyze, test, and Android release-build jobs to CI.
- [ ] Raise line coverage from the recorded 51.1% toward the 80% target; API and BigData coverage need the most work.
- [ ] Automate loading the course catalogue for clean dev/test databases and verify no demo data enters production.
- [ ] Complete a final regression run against a production-like PostgreSQL database before releasing mobile or web changes.