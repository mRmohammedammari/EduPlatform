using System.Data;
using Microsoft.Data.SqlClient;
using Npgsql;
using NpgsqlTypes;

var sourceConnectionString = Environment.GetEnvironmentVariable("SQLSERVER_MIGRATION_CONNECTION");
var targetConnectionString = Environment.GetEnvironmentVariable("POSTGRES_MIGRATION_CONNECTION");
var verifyOnly = args.Contains("--verify-only", StringComparer.OrdinalIgnoreCase);
if (string.IsNullOrWhiteSpace(sourceConnectionString) || string.IsNullOrWhiteSpace(targetConnectionString))
{
    Console.Error.WriteLine(
        "Set SQLSERVER_MIGRATION_CONNECTION and POSTGRES_MIGRATION_CONNECTION before running this tool.");
    return 2;
}

string[] tables =
[
    "Users",
    "Courses",
    "CourseCategories",
    "AuditLogs",
    "Questions",
    "Notifications",
    "Modules",
    "CourseResources",
    "CoursePrerequisites",
    "Enrollments",
    "RefreshTokens",
    "CourseReviews",
    "ModuleProgresses",
    "CourseReviewReports"
];

var primaryKeys = new Dictionary<string, string[]>(StringComparer.Ordinal)
{
    ["CoursePrerequisites"] = ["CourseId", "PrerequisiteCourseId"],
    ["Enrollments"] = ["UserId", "CourseId"]
};

await using var source = new SqlConnection(sourceConnectionString);
await using var target = new NpgsqlConnection(targetConnectionString);
await source.OpenAsync();
await target.OpenAsync();

var migrationCount = await ScalarLongAsync(
    target,
    "SELECT COUNT(*) FROM \"__EFMigrationsHistory\";");
if (migrationCount == 0)
    throw new InvalidOperationException("Apply the PostgreSQL EF migrations before copying SQL Server data.");

var duplicateEmails = await SqlScalarLongAsync(
    source,
    "SELECT COUNT(*) FROM (SELECT LOWER(Email) AS NormalizedEmail FROM dbo.Users GROUP BY LOWER(Email) HAVING COUNT(*) > 1) AS duplicates;");
if (duplicateEmails != 0)
    throw new InvalidOperationException(
        $"Source contains {duplicateEmails} case-insensitive duplicate email group(s). Resolve them before migration.");

if (verifyOnly)
{
    foreach (var table in tables)
    {
        var sourceRows = await SqlScalarLongAsync(source, $"SELECT COUNT_BIG(*) FROM [dbo].[{table}];");
        var targetRows = await ScalarLongAsync(target, $"SELECT COUNT(*) FROM {QuoteIdentifier(table)};");
        Console.WriteLine($"{table}: SQL Server={sourceRows}, PostgreSQL={targetRows}");
        if (sourceRows != targetRows)
            throw new InvalidOperationException($"Row-count mismatch for {table}.");

        var keyColumns = primaryKeys.GetValueOrDefault(table, ["Id"]);
        var sourceKeys = await ReadSqlKeysAsync(source, table, keyColumns);
        var targetKeys = await ReadPostgresKeysAsync(target, table, keyColumns);
        if (!sourceKeys.SetEquals(targetKeys))
            throw new InvalidOperationException($"Primary-key mismatch for {table}.");
        Console.WriteLine($"{table}: primary keys match");
    }

    var sourceEmails = await ReadSqlStringsAsync(
        source,
        "SELECT Email FROM dbo.Users;");
    var targetEmails = await ReadPostgresStringsAsync(
        target,
        "SELECT \"Email\" FROM \"Users\";");
    var normalizedSourceEmails = sourceEmails
        .Select(email => email.Trim().ToLowerInvariant())
        .OrderBy(email => email, StringComparer.Ordinal)
        .ToArray();
    var normalizedTargetEmails = targetEmails
        .OrderBy(email => email, StringComparer.Ordinal)
        .ToArray();
    if (!normalizedSourceEmails.SequenceEqual(normalizedTargetEmails, StringComparer.Ordinal))
        throw new InvalidOperationException("Normalized user email values differ between databases.");
    Console.WriteLine($"Users.Email: {normalizedTargetEmails.Length} normalized email values match");

    await VerifyTimestampRangesAsync(source, target);
    await VerifyForeignKeysAsync(target);
    await VerifyUnconstrainedReferencesAsync(source, target);
    Console.WriteLine("Read-only row-count, primary-key, and foreign-key verification passed. No database rows were changed.");
    return 0;
}

foreach (var table in tables)
{
    var rowCount = await ScalarLongAsync(target, $"SELECT COUNT(*) FROM {QuoteIdentifier(table)};");
    if (rowCount != 0)
        throw new InvalidOperationException(
            $"Target table {table} is not empty ({rowCount} rows). Migration aborted without changes.");
}

var sourceRowCounts = new Dictionary<string, long>(StringComparer.Ordinal);
foreach (var table in tables)
    sourceRowCounts[table] = await SqlScalarLongAsync(source, $"SELECT COUNT_BIG(*) FROM [dbo].[{table}];");

await using var transaction = await target.BeginTransactionAsync();
foreach (var table in tables)
{
    var copied = await CopyTableAsync(source, target, transaction, table);
    var targetRows = await ScalarLongAsync(
        target,
        $"SELECT COUNT(*) FROM {QuoteIdentifier(table)};",
        transaction);
    if (copied != sourceRowCounts[table] || targetRows != sourceRowCounts[table])
        throw new InvalidOperationException(
            $"Row-count mismatch for {table}: SQL Server={sourceRowCounts[table]}, copied={copied}, PostgreSQL={targetRows}.");
    Console.WriteLine($"{table}: {copied} rows copied and verified");
}

await transaction.CommitAsync();
Console.WriteLine("Migration committed. SQL Server source was read-only and left unchanged.");
return 0;

static async Task<long> CopyTableAsync(
    SqlConnection source,
    NpgsqlConnection target,
    NpgsqlTransaction transaction,
    string table)
{
    await using var select = new SqlCommand($"SELECT * FROM [dbo].[{table}];", source);
    await using var reader = await select.ExecuteReaderAsync(CommandBehavior.SequentialAccess);

    var columnNames = Enumerable.Range(0, reader.FieldCount)
        .Select(reader.GetName)
        .ToArray();
    var quotedColumns = string.Join(", ", columnNames.Select(QuoteIdentifier));
    var parameters = string.Join(", ", Enumerable.Range(1, columnNames.Length).Select(index => $"@p{index}"));
    var insertSql = $"INSERT INTO {QuoteIdentifier(table)} ({quotedColumns}) VALUES ({parameters});";

    await using var insert = new NpgsqlCommand(insertSql, target, transaction);
    for (var index = 0; index < columnNames.Length; index++)
    {
        insert.Parameters.Add(new NpgsqlParameter($"p{index + 1}", GetNpgsqlType(reader.GetFieldType(index))));
    }

    await insert.PrepareAsync();
    long copied = 0;
    while (await reader.ReadAsync())
    {
        for (var index = 0; index < columnNames.Length; index++)
        {
            var value = reader.IsDBNull(index) ? DBNull.Value : reader.GetValue(index);
            insert.Parameters[index].Value = NormalizeValue(columnNames[index], value);
        }

        await insert.ExecuteNonQueryAsync();
        copied++;
    }

    return copied;
}

static async Task<long> ScalarLongAsync(
    NpgsqlConnection connection,
    string sql,
    NpgsqlTransaction? transaction = null)
{
    await using var command = new NpgsqlCommand(sql, connection, transaction);
    var result = await command.ExecuteScalarAsync();
    return Convert.ToInt64(result);
}

static async Task<long> SqlScalarLongAsync(SqlConnection connection, string sql)
{
    await using var command = new SqlCommand(sql, connection);
    var result = await command.ExecuteScalarAsync();
    return Convert.ToInt64(result);
}

static async Task<List<string>> ReadSqlStringsAsync(SqlConnection connection, string sql)
{
    await using var command = new SqlCommand(sql, connection);
    await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SequentialAccess);
    var values = new List<string>();
    while (await reader.ReadAsync())
        values.Add(reader.GetString(0));
    return values;
}

static async Task<List<string>> ReadPostgresStringsAsync(NpgsqlConnection connection, string sql)
{
    await using var command = new NpgsqlCommand(sql, connection);
    await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SequentialAccess);
    var values = new List<string>();
    while (await reader.ReadAsync())
        values.Add(reader.GetString(0));
    return values;
}

static string QuoteIdentifier(string value) => $"\"{value.Replace("\"", "\"\"")}\"";

static NpgsqlDbType GetNpgsqlType(Type type)
{
    type = Nullable.GetUnderlyingType(type) ?? type;
    if (type == typeof(string) || type == typeof(char)) return NpgsqlDbType.Text;
    if (type == typeof(Guid)) return NpgsqlDbType.Uuid;
    if (type == typeof(bool)) return NpgsqlDbType.Boolean;
    if (type == typeof(byte) || type == typeof(short)) return NpgsqlDbType.Smallint;
    if (type == typeof(int)) return NpgsqlDbType.Integer;
    if (type == typeof(long)) return NpgsqlDbType.Bigint;
    if (type == typeof(decimal)) return NpgsqlDbType.Numeric;
    if (type == typeof(double)) return NpgsqlDbType.Double;
    if (type == typeof(float)) return NpgsqlDbType.Real;
    if (type == typeof(DateTime) || type == typeof(DateTimeOffset)) return NpgsqlDbType.TimestampTz;
    if (type == typeof(byte[])) return NpgsqlDbType.Bytea;

    throw new NotSupportedException($"No PostgreSQL type mapping is defined for SQL Server type {type.Name}.");
}

static object NormalizeValue(string column, object value)
{
    if (value is DBNull) return value;
    if (column.Equals("Email", StringComparison.OrdinalIgnoreCase) && value is string email)
        return email.Trim().ToLowerInvariant();
    if (value is DateTime dateTime)
    {
        return dateTime.Kind switch
        {
            DateTimeKind.Utc => dateTime,
            DateTimeKind.Local => dateTime.ToUniversalTime(),
            _ => DateTime.SpecifyKind(dateTime, DateTimeKind.Utc)
        };
    }

    return value;
}

static async Task<HashSet<string>> ReadSqlKeysAsync(SqlConnection connection, string table, string[] keyColumns)
{
    var columns = string.Join(", ", keyColumns.Select(column => $"[{column}]").ToArray());
    await using var command = new SqlCommand($"SELECT {columns} FROM [dbo].[{table}];", connection);
    await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SequentialAccess);
    var values = new HashSet<string>(StringComparer.Ordinal);
    while (await reader.ReadAsync())
        values.Add(FormatKey(reader, keyColumns.Length));
    return values;
}

static async Task<HashSet<string>> ReadPostgresKeysAsync(
    NpgsqlConnection connection,
    string table,
    string[] keyColumns)
{
    var columns = string.Join(", ", keyColumns.Select(QuoteIdentifier));
    await using var command = new NpgsqlCommand($"SELECT {columns} FROM {QuoteIdentifier(table)};", connection);
    await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SequentialAccess);
    var values = new HashSet<string>(StringComparer.Ordinal);
    while (await reader.ReadAsync())
        values.Add(FormatKey(reader, keyColumns.Length));
    return values;
}

static string FormatKey(System.Data.Common.DbDataReader reader, int columnCount)
{
    var components = new string[columnCount];
    for (var index = 0; index < columnCount; index++)
    {
        var value = reader.GetValue(index);
        components[index] = value is Guid guid
            ? guid.ToString("D")
            : Convert.ToString(value, System.Globalization.CultureInfo.InvariantCulture) ?? string.Empty;
    }

    return string.Join("|", components);
}

static async Task VerifyForeignKeysAsync(NpgsqlConnection connection)
{
    var checks = new Dictionary<string, string>(StringComparer.Ordinal)
    {
        ["Modules.CourseId -> Courses.Id"] = "SELECT COUNT(*) FROM \"Modules\" m LEFT JOIN \"Courses\" c ON c.\"Id\" = m.\"CourseId\" WHERE c.\"Id\" IS NULL;",
        ["CourseResources.CourseId -> Courses.Id"] = "SELECT COUNT(*) FROM \"CourseResources\" r LEFT JOIN \"Courses\" c ON c.\"Id\" = r.\"CourseId\" WHERE c.\"Id\" IS NULL;",
        ["RefreshTokens.UserId -> Users.Id"] = "SELECT COUNT(*) FROM \"RefreshTokens\" t LEFT JOIN \"Users\" u ON u.\"Id\" = t.\"UserId\" WHERE u.\"Id\" IS NULL;",
        ["CoursePrerequisites.CourseId -> Courses.Id"] = "SELECT COUNT(*) FROM \"CoursePrerequisites\" p LEFT JOIN \"Courses\" c ON c.\"Id\" = p.\"CourseId\" WHERE c.\"Id\" IS NULL;",
        ["CoursePrerequisites.PrerequisiteCourseId -> Courses.Id"] = "SELECT COUNT(*) FROM \"CoursePrerequisites\" p LEFT JOIN \"Courses\" c ON c.\"Id\" = p.\"PrerequisiteCourseId\" WHERE c.\"Id\" IS NULL;",
        ["Enrollments.UserId -> Users.Id"] = "SELECT COUNT(*) FROM \"Enrollments\" e LEFT JOIN \"Users\" u ON u.\"Id\" = e.\"UserId\" WHERE u.\"Id\" IS NULL;",
        ["Enrollments.CourseId -> Courses.Id"] = "SELECT COUNT(*) FROM \"Enrollments\" e LEFT JOIN \"Courses\" c ON c.\"Id\" = e.\"CourseId\" WHERE c.\"Id\" IS NULL;",
        ["CourseReviews.CourseId -> Courses.Id"] = "SELECT COUNT(*) FROM \"CourseReviews\" r LEFT JOIN \"Courses\" c ON c.\"Id\" = r.\"CourseId\" WHERE c.\"Id\" IS NULL;",
        ["CourseReviews.UserId -> Users.Id"] = "SELECT COUNT(*) FROM \"CourseReviews\" r LEFT JOIN \"Users\" u ON u.\"Id\" = r.\"UserId\" WHERE u.\"Id\" IS NULL;",
        ["ModuleProgresses.ModuleId -> Modules.Id"] = "SELECT COUNT(*) FROM \"ModuleProgresses\" p LEFT JOIN \"Modules\" m ON m.\"Id\" = p.\"ModuleId\" WHERE m.\"Id\" IS NULL;",
        ["ModuleProgresses.UserId -> Users.Id"] = "SELECT COUNT(*) FROM \"ModuleProgresses\" p LEFT JOIN \"Users\" u ON u.\"Id\" = p.\"UserId\" WHERE u.\"Id\" IS NULL;",
        ["CourseReviewReports.ReviewId -> CourseReviews.Id"] = "SELECT COUNT(*) FROM \"CourseReviewReports\" rr LEFT JOIN \"CourseReviews\" r ON r.\"Id\" = rr.\"ReviewId\" WHERE r.\"Id\" IS NULL;",
        ["CourseReviewReports.ReporterId -> Users.Id"] = "SELECT COUNT(*) FROM \"CourseReviewReports\" rr LEFT JOIN \"Users\" u ON u.\"Id\" = rr.\"ReporterId\" WHERE u.\"Id\" IS NULL;"
    };

    foreach (var check in checks)
    {
        var orphanCount = await ScalarLongAsync(connection, check.Value);
        Console.WriteLine($"FK {check.Key}: {orphanCount} orphan rows");
        if (orphanCount != 0)
            throw new InvalidOperationException($"Foreign-key verification failed for {check.Key}.");
    }
}

static async Task VerifyUnconstrainedReferencesAsync(SqlConnection source, NpgsqlConnection target)
{
    var checks = new (string Name, string Sql, string Postgres)[]
    {
        (
            "Questions.CourseId -> Courses.Id (legacy, no FK constraint)",
            "SELECT COUNT_BIG(*) FROM dbo.Questions q LEFT JOIN dbo.Courses c ON c.Id = q.CourseId WHERE c.Id IS NULL;",
            "SELECT COUNT(*) FROM \"Questions\" q LEFT JOIN \"Courses\" c ON c.\"Id\" = q.\"CourseId\" WHERE c.\"Id\" IS NULL;"),
        (
            "Courses.InstructorId -> Users.Id (no FK constraint)",
            "SELECT COUNT_BIG(*) FROM dbo.Courses c LEFT JOIN dbo.Users u ON u.Id = c.InstructorId WHERE u.Id IS NULL;",
            "SELECT COUNT(*) FROM \"Courses\" c LEFT JOIN \"Users\" u ON u.\"Id\" = c.\"InstructorId\" WHERE u.\"Id\" IS NULL;"),
        (
            "Notifications.UserId -> Users.Id (no FK constraint)",
            "SELECT COUNT_BIG(*) FROM dbo.Notifications n LEFT JOIN dbo.Users u ON u.Id = n.UserId WHERE u.Id IS NULL;",
            "SELECT COUNT(*) FROM \"Notifications\" n LEFT JOIN \"Users\" u ON u.\"Id\" = n.\"UserId\" WHERE u.\"Id\" IS NULL;"),
        (
            "ModuleProgresses.CourseId -> Courses.Id (no FK constraint)",
            "SELECT COUNT_BIG(*) FROM dbo.ModuleProgresses p LEFT JOIN dbo.Courses c ON c.Id = p.CourseId WHERE c.Id IS NULL;",
            "SELECT COUNT(*) FROM \"ModuleProgresses\" p LEFT JOIN \"Courses\" c ON c.\"Id\" = p.\"CourseId\" WHERE c.\"Id\" IS NULL;"),
        (
            "AuditLogs.ActorUserId -> Users.Id (nullable, no FK constraint)",
            "SELECT COUNT_BIG(*) FROM dbo.AuditLogs a LEFT JOIN dbo.Users u ON u.Id = a.ActorUserId WHERE a.ActorUserId IS NOT NULL AND u.Id IS NULL;",
            "SELECT COUNT(*) FROM \"AuditLogs\" a LEFT JOIN \"Users\" u ON u.\"Id\" = a.\"ActorUserId\" WHERE a.\"ActorUserId\" IS NOT NULL AND u.\"Id\" IS NULL;")
    };

    foreach (var check in checks)
    {
        var sourceCount = await SqlScalarLongAsync(source, check.Sql);
        var targetCount = await ScalarLongAsync(target, check.Postgres);
        Console.WriteLine($"Unconstrained reference {check.Name}: SQL Server={sourceCount}, PostgreSQL={targetCount}");
        if (sourceCount != targetCount)
            throw new InvalidOperationException($"Unconstrained reference count mismatch for {check.Name}.");
    }
}

static async Task VerifyTimestampRangesAsync(SqlConnection source, NpgsqlConnection target)
{
    var columnsByTable = new Dictionary<string, string[]>(StringComparer.Ordinal)
    {
        ["Users"] = ["CreatedAt"],
        ["Courses"] = ["CreatedAt"],
        ["CourseCategories"] = ["CreatedAt"],
        ["AuditLogs"] = ["CreatedAt"],
        ["CourseResources"] = ["CreatedAt"],
        ["CourseReviews"] = ["CreatedAt"],
        ["CourseReviewReports"] = ["CreatedAt"],
        ["Enrollments"] = ["EnrolledAt"],
        ["Notifications"] = ["CreatedAt"],
        ["RefreshTokens"] = ["CreatedAt", "ExpiresAt", "RevokedAt"],
        ["ModuleProgresses"] = ["CompletedAt", "UpdatedAt"]
    };

    foreach (var table in columnsByTable)
    foreach (var column in table.Value)
    {
        var sourceRange = await ReadSqlTimestampRangeAsync(source, table.Key, column);
        var targetRange = await ReadPostgresTimestampRangeAsync(target, table.Key, column);
        if (sourceRange.Count != targetRange.Count
            || !TimestampValuesMatch(sourceRange.Minimum, targetRange.Minimum)
            || !TimestampValuesMatch(sourceRange.Maximum, targetRange.Maximum))
        {
            throw new InvalidOperationException($"Timestamp range mismatch for {table.Key}.{column}.");
        }

        Console.WriteLine($"{table.Key}.{column}: {sourceRange.Count} timestamps and ranges match");
    }
}

static async Task<(long Count, DateTime? Minimum, DateTime? Maximum)> ReadSqlTimestampRangeAsync(
    SqlConnection connection,
    string table,
    string column)
{
    await using var command = new SqlCommand(
        $"SELECT COUNT_BIG([{column}]), MIN([{column}]), MAX([{column}]) FROM [dbo].[{table}];",
        connection);
    await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SingleRow);
    await reader.ReadAsync();
    DateTime? minimum = reader.IsDBNull(1) ? null : (DateTime)NormalizeValue(column, reader.GetDateTime(1));
    DateTime? maximum = reader.IsDBNull(2) ? null : (DateTime)NormalizeValue(column, reader.GetDateTime(2));
    return (reader.GetInt64(0), minimum, maximum);
}

static async Task<(long Count, DateTime? Minimum, DateTime? Maximum)> ReadPostgresTimestampRangeAsync(
    NpgsqlConnection connection,
    string table,
    string column)
{
    await using var command = new NpgsqlCommand(
        $"SELECT COUNT({QuoteIdentifier(column)}), MIN({QuoteIdentifier(column)}), MAX({QuoteIdentifier(column)}) FROM {QuoteIdentifier(table)};",
        connection);
    await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SingleRow);
    await reader.ReadAsync();
    DateTime? minimum = reader.IsDBNull(1) ? null : reader.GetDateTime(1);
    DateTime? maximum = reader.IsDBNull(2) ? null : reader.GetDateTime(2);
    return (reader.GetInt64(0), minimum, maximum);
}

static bool TimestampValuesMatch(DateTime? source, DateTime? target)
{
    if (source is null || target is null)
        return source is null && target is null;

    return Math.Abs((source.Value - target.Value).Ticks) <= 10;
}