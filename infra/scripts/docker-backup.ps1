<#
.SYNOPSIS
    Sauvegarde la base PostgreSQL de la pile Docker ODDS ANALYST.

.DESCRIPTION
    - Lit POSTGRES_DB, POSTGRES_USER et POSTGRES_PASSWORD depuis .env.
    - Exécute pg_dump DANS le conteneur db (aucun client PostgreSQL requis).
    - Copie l'archive compressée dans infra/backups.
    - Supprime les archives de plus de 30 jours.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File infra/scripts/docker-backup.ps1
#>

[CmdletBinding()]
param(
    [int]$RetentionDays = 30
)

$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Resolve-Path (Join-Path $scriptDir '..\..')
$envFile = Join-Path $projectRoot '.env'
$backupDir = Join-Path $projectRoot 'infra\backups'

if (-not (Test-Path $envFile)) { throw "Fichier .env introuvable." }
if (-not (Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }

# --- Lecture du .env --------------------------------------------------------
$config = @{}
Get-Content $envFile | Where-Object { $_ -match '^\s*[^#].*=' } | ForEach-Object {
    $parts = $_ -split '=', 2
    $config[$parts[0].Trim()] = $parts[1].Trim()
}

$dbName = $config['POSTGRES_DB']
$dbUser = $config['POSTGRES_USER']
if (-not $dbName -or -not $dbUser) {
    throw "POSTGRES_DB et POSTGRES_USER doivent être définis dans .env."
}

Push-Location $projectRoot
try {
    $running = & docker compose ps --status running --services 2>$null
    if ($LASTEXITCODE -ne 0 -or $running -notcontains 'db') {
        throw "Le service db n'est pas démarré. Lancez : docker compose up -d db"
    }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $target = Join-Path $backupDir "odds_analyst-$stamp.dump"
    $containerFile = "/tmp/odds_analyst-$stamp.dump"

    Write-Host "Sauvegarde de $dbName vers $target ..."
    & docker compose exec -T db pg_dump -U $dbUser -d $dbName -F c -Z 9 -f $containerFile
    if ($LASTEXITCODE -ne 0) { throw "Échec de pg_dump (code $LASTEXITCODE)." }

    & docker compose cp "db:$containerFile" $target
    if ($LASTEXITCODE -ne 0) { throw "Échec de la copie de l'archive." }

    & docker compose exec -T db rm -f $containerFile | Out-Null
}
finally {
    Pop-Location
}

$size = (Get-Item $target).Length
if ($size -lt 1024) { throw "Sauvegarde suspecte : $size octets." }

Write-Host ("Sauvegarde réussie : {0:N0} octets" -f $size) -ForegroundColor Green

# --- Purge des anciennes sauvegardes ---------------------------------------
$limit = (Get-Date).AddDays(-$RetentionDays)
Get-ChildItem $backupDir -Filter '*.dump' |
    Where-Object { $_.LastWriteTime -lt $limit } |
    ForEach-Object {
        Write-Host "Suppression de l'ancienne sauvegarde $($_.Name)"
        Remove-Item $_.FullName -Force
    }
