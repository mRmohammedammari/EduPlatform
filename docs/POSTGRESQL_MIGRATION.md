# PostgreSQL Migration

The API can run on PostgreSQL or SQL Server. PostgreSQL uses a separate EF migration assembly; the existing SQL Server migrations remain available for rollback. The migration utility copies SQL Server rows to an empty PostgreSQL schema in dependency order and in one target transaction. It never writes to the SQL Server source.

## Local Compose

1. Keep the existing `.env` file private and ignored by Git. It must contain `SQLSERVER_SA_PASSWORD`, `POSTGRES_PASSWORD`, `JWT_SECRET_KEY`, and `DATABASE_PROVIDER=PostgreSQL`.
2. Start the new PostgreSQL service without recreating the SQL Server source:

```powershell
docker compose up -d postgres
```

3. Run the migration from the repository root:

```powershell
.\scripts\postgres-migration\migrate.ps1
```

The script loads secrets into process memory, applies the PostgreSQL EF migration, verifies the destination tables are empty, checks for case-insensitive duplicate user emails, and copies tables in dependency order. It verifies source, copied, and target row counts inside one PostgreSQL transaction and aborts rather than overwriting a non-empty target.

After the copy, run the read-only reconciliation:

```powershell
.\scripts\postgres-migration\migrate.ps1 -VerifyOnly
```

This compares row counts and primary-key sets for all 14 tables, checks normalized user emails, validates the 13 modeled foreign keys, and compares legacy references that do not have a database FK. It never changes either database. Existing orphan `Questions.CourseId` values are reported and preserved for review rather than silently deleted.

4. Rebuild and start the API after the copy completes:

```powershell
docker compose up -d --build api
```

The API remains on `http://localhost:5053` for local development. The mobile Android emulator reaches it at `http://10.0.2.2:5053/api`; see [the mobile guide](../mobile/eduplatform_mobile/README.md).

## Safety and Rollback

- Take a SQL Server backup before a real cutover.
- SQL Server and its named volume are intentionally retained. The API switches providers through `DATABASE_PROVIDER`.
- After PostgreSQL begins receiving new writes, switching the API back to SQL Server alone would lose those later writes. Reconcile them before rollback.
- The Compose PostgreSQL port is bound to `127.0.0.1:5434`; do not expose the database publicly.
- The one-time migration normalizes email casing and treats SQL Server `DateTime` values as UTC, matching the application's `DateTime.UtcNow` usage. Resolve any duplicate emails before rerunning.
- The local Compose stack is not production-ready by itself. Use managed PostgreSQL, valid HTTPS, private database networking, backups, and a production payment provider before deployment.