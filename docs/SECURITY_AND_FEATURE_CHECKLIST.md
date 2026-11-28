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

- [ ] Upgrade from .NET 8 to a supported .NET LTS release before public launch; .NET 8 support ended on 2026-11-10.
- [ ] Add a dedicated login/register rate limit and verify lockout/abuse handling; current global limiting alone is not a login-specific policy.
- [ ] Reduce the 24-hour access-token lifetime and review refresh-token rotation, revocation, storage, and device/session management.
- [ ] Make production CORS origins configuration-driven and allow only the production web origin.
- [ ] Review all public Docker bindings; PostgreSQL is loopback-only, but database, cache, Kafka, Cassandra, and API ports must not be public in production.
- [ ] Replace development/self-signed TLS with a trusted certificate and verify forwarded headers, secure cookies, HSTS, and media `PublicBaseUrl`.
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
- [ ] Add automated PostgreSQL integration tests to CI for auth, catalogue, enrollment, and progress persistence.
- [ ] Add Flutter analyze, test, and Android release-build jobs to CI.
- [ ] Raise line coverage from the recorded 51.1% toward the 80% target; API and BigData coverage need the most work.
- [ ] Automate loading the course catalogue for clean dev/test databases and verify no demo data enters production.
- [ ] Complete a final regression run against a production-like PostgreSQL database before releasing mobile or web changes.