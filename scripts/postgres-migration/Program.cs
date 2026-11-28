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
    }

    Console.WriteLine("Read-only verification passed. No database rows were changed.");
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