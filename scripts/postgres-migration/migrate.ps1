param(
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$envFile = Join-Path $repositoryRoot '.env'
if (-not (Test-Path $envFile)) {
    throw 'Create the ignored root .env file from .env.example before migrating.'
}

$settings = @{}
foreach ($line in Get-Content $envFile) {
    $trimmed = $line.Trim()
    if ($trimmed.Length -eq 0 -or $trimmed.StartsWith('#')) { continue }
    $separator = $trimmed.IndexOf('=')
    if ($separator -lt 1) { continue }

    $name = $trimmed.Substring(0, $separator).Trim()
    $value = $trimmed.Substring($separator + 1).Trim()
    if ($value.Length -ge 2 -and $value.StartsWith("'") -and $value.EndsWith("'")) {
        $value = $value.Substring(1, $value.Length - 2).Replace("\'", "'")
    }
    elseif ($value.Length -ge 2 -and $value.StartsWith('"') -and $value.EndsWith('"')) {
        $value = $value.Substring(1, $value.Length - 2).Replace('\"', '"')
    }

    $settings[$name] = $value
}

foreach ($requiredName in @('SQLSERVER_SA_PASSWORD', 'POSTGRES_PASSWORD', 'JWT_SECRET_KEY')) {
    if ([string]::IsNullOrWhiteSpace($settings[$requiredName])) {
        throw "Required setting $requiredName is missing from .env."
    }
}

$sqlConnection = New-Object System.Data.Common.DbConnectionStringBuilder
$sqlConnection['Server'] = 'localhost,1433'
$sqlConnection['Database'] = 'EduPlatformDB'
$sqlConnection['User ID'] = 'sa'
$sqlConnection['Password'] = $settings['SQLSERVER_SA_PASSWORD']
$sqlConnection['Encrypt'] = $true
$sqlConnection['TrustServerCertificate'] = $true

$postgresConnection = New-Object System.Data.Common.DbConnectionStringBuilder
$postgresConnection['Host'] = 'localhost'
$postgresConnection['Port'] = 5434
$postgresConnection['Database'] = 'EduPlatformDB'
$postgresConnection['Username'] = 'eduplatform'
$postgresConnection['Password'] = $settings['POSTGRES_PASSWORD']

$env:Database__Provider = 'PostgreSQL'
$env:ConnectionStrings__PostgreSql = $postgresConnection.ConnectionString
$env:Database__ApplyMigrations = 'false'
$env:Jwt__Key = $settings['JWT_SECRET_KEY']
$env:SQLSERVER_MIGRATION_CONNECTION = $sqlConnection.ConnectionString
$env:POSTGRES_MIGRATION_CONNECTION = $postgresConnection.ConnectionString

Push-Location $repositoryRoot
try {
    if (-not $VerifyOnly) {
        dotnet ef database update --project EduPlatform.API --startup-project EduPlatform.API --context EduDbContext --no-build
        if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL schema migration failed.' }
    }

    if ($VerifyOnly) {
        dotnet run --project scripts\postgres-migration\EduPlatform.PostgresMigration.csproj --no-restore -- --verify-only
        if ($LASTEXITCODE -ne 0) { throw 'Read-only data verification failed.' }
    }
    else {
        dotnet run --project scripts\postgres-migration\EduPlatform.PostgresMigration.csproj --no-restore
        if ($LASTEXITCODE -ne 0) { throw 'SQL Server data copy failed; check the error above. SQL Server remains unchanged.' }
    }
}
finally {
    Pop-Location
    Remove-Item Env:SQLSERVER_MIGRATION_CONNECTION -ErrorAction SilentlyContinue
    Remove-Item Env:POSTGRES_MIGRATION_CONNECTION -ErrorAction SilentlyContinue
    Remove-Item Env:ConnectionStrings__PostgreSql -ErrorAction SilentlyContinue
    Remove-Item Env:Jwt__Key -ErrorAction SilentlyContinue
    Remove-Item Env:Database__Provider -ErrorAction SilentlyContinue
    Remove-Item Env:Database__ApplyMigrations -ErrorAction SilentlyContinue
}