# Configura los secretos de GitHub Actions y (opcional) crea la infraestructura con Terraform.
# Las claves las escribes TU: no se muestran en pantalla, no se guardan en disco ni en el repositorio.
# Requisito: GitHub CLI (gh) con la sesion iniciada.
#   powershell -ExecutionPolicy Bypass -File scripts\configurar-nube.ps1
$ErrorActionPreference = 'Stop'
$repo = 'omarsalinas3/practica3-gestor-proyectos'
$raiz = Split-Path -Parent $PSScriptRoot

gh auth status *> $null
if ($LASTEXITCODE -ne 0) { Write-Host 'Primero inicia sesion con:  gh auth login' -ForegroundColor Red; exit 1 }

function Leer-Secreto([string]$nombre, [string]$ayuda) {
    Write-Host "`n$nombre" -ForegroundColor Cyan
    Write-Host "  $ayuda"
    $seguro = Read-Host -AsSecureString '  Pega el valor y presiona Enter (Enter vacio = omitir)'
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim() }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Guardar-Secreto([string]$nombre, [string]$valor) {
    if (-not $valor) { Write-Host '  omitido' -ForegroundColor Yellow; return }
    gh secret set $nombre -R $repo --body $valor
    if ($LASTEXITCODE -ne 0) { Write-Host "  no se pudo guardar $nombre" -ForegroundColor Red; exit 1 }
    Write-Host "  $nombre guardado en GitHub" -ForegroundColor Green
}

Guardar-Secreto 'RENDER_API_KEY' (Leer-Secreto 'RENDER_API_KEY' 'https://dashboard.render.com/u/settings#api-keys  ->  Create API Key')
Guardar-Secreto 'NEON_API_KEY' (Leer-Secreto 'NEON_API_KEY' 'https://console.neon.tech/app/settings/api-keys  ->  Create new API key')

$pg = Leer-Secreto 'PG_CONN_STR' 'Neon -> proyecto gestor-proyectos -> Connect -> copia la cadena que empieza con postgresql://'
if ($pg) {
    if ($pg -notmatch '^postgres(ql)?://') { Write-Host '  Debe empezar con postgresql://' -ForegroundColor Red; exit 1 }
    # Terraform necesita la conexion directa (sin pooler) y no admite el parametro channel_binding.
    $pg = $pg -replace '-pooler\.', '.' -replace 'channel_binding=[^&]*&?', ''
    $pg = $pg.TrimEnd('&', '?')
}
Guardar-Secreto 'PG_CONN_STR' $pg

$archivoToken = Join-Path $raiz 'monitoreo\secretos\token_nube'
if (Test-Path $archivoToken) {
    Write-Host "`nMETRICS_TOKEN" -ForegroundColor Cyan
    Write-Host '  Se usa el token generado en monitoreo\secretos\token_nube (el mismo que usa Prometheus).'
    Guardar-Secreto 'METRICS_TOKEN' ((Get-Content $archivoToken -Raw).Trim())
}
else {
    Write-Host "`nNo existe monitoreo\secretos\token_nube; genera uno con:  openssl rand -hex 24" -ForegroundColor Yellow
    Guardar-Secreto 'METRICS_TOKEN' (Leer-Secreto 'METRICS_TOKEN' 'Token de al menos 24 caracteres')
}

Write-Host "`nSecretos en el repositorio:" -ForegroundColor Cyan
gh secret list -R $repo

$r = Read-Host "`nCrear la infraestructura ahora con Terraform? (s/n)"
if ($r -match '^[sS]') {
    gh workflow run infraestructura.yml -R $repo -f accion=apply
    Start-Sleep -Seconds 8
    $id = gh run list -R $repo --workflow infraestructura.yml --limit 1 --json databaseId --jq '.[0].databaseId'
    Write-Host "Ejecucion $id en marcha: https://github.com/$repo/actions/runs/$id"
    gh run watch $id -R $repo --exit-status
    if ($LASTEXITCODE -eq 0) { Write-Host "`nListo. Avisale a Claude para configurar el despliegue y el monitoreo." -ForegroundColor Green }
    else { Write-Host "`nLa ejecucion fallo. Avisale a Claude para revisar el registro." -ForegroundColor Yellow }
}
