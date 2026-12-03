<#
.SYNOPSIS
    Restaure une sauvegarde dans la base PostgreSQL de la pile Docker.

.DESCRIPTION
    - Arrête l'API et l'interface pour libérer les connexions.
    - Copie l'archive dans le conteneur db.
    - Restaure avec pg_restore --clean --if-exists --no-owner.
    - Redémarre la pile ; les migrations Alembic sont rejouées au démarrage.

    ATTENTION : la restauration remplace le contenu actuel de la base.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File infra/scripts/docker-restore.ps1 `
      -BackupFile infra\backups\odds_analyst-20261123-120000.dump
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BackupFile
)

$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Resolve-Path (Join-Path $scriptDir '..\..')
$envFile = Join-Path $projectRoot '.env'

if (-not (Test-Path $envFile)) { throw "Fichier .env introuvable." }
if (-not (Test-Path $BackupFile)) { throw "Sauvegarde introuvable : $BackupFile" }

$archive = (Resolve-Path $BackupFile).Path
if ((Get-Item $archive).Length -lt 1024) { throw "Archive suspecte : fichier trop petit." }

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
    Write-Host "Démarrage de PostgreSQL ..."
    & docker compose up -d db
    if ($LASTEXITCODE -ne 0) { throw "Impossible de démarrer le service db." }

    Write-Host "Attente de PostgreSQL ..."
    $ready = $false
    for ($i = 0; $i -lt 60; $i++) {
        & docker compose exec -T db pg_isready -U $dbUser -d $dbName *> $null
        if ($LASTEXITCODE -eq 0) { $ready = $true; break }
        Start-Sleep -Seconds 2
    }
    if (-not $ready) { throw "PostgreSQL n'est pas prêt après 120 secondes." }

    Write-Host "Arrêt de l'API et de l'interface ..."
    & docker compose stop web api | Out-Null

    $containerFile = '/tmp/odds_analyst-restore.dump'
    Write-Host "Copie de l'archive dans le conteneur ..."
    & docker compose cp $archive "db:$containerFile"
    if ($LASTEXITCODE -ne 0) { throw "Échec de la copie de l'archive." }

    Write-Host "Restauration de $dbName ..."
    & docker compose exec -T db pg_restore -U $dbUser -d $dbName --clean --if-exists --no-owner --no-privileges $containerFile
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "pg_restore a signalé des avertissements (code $LASTEXITCODE). Vérifiez les journaux."
    }

    & docker compose exec -T db rm -f $containerFile | Out-Null

    Write-Host "Redémarrage de la pile ..."
    & docker compose up -d
    if ($LASTEXITCODE -ne 0) { throw "Impossible de redémarrer la pile." }

    Write-Host "Restauration terminée. Suivez le démarrage avec : docker compose logs -f api" -ForegroundColor Green
}
finally {
    Pop-Location
}
