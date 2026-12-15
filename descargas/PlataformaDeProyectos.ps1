# Plataforma de Proyectos SMCI - Descarga semanal de Google Drive a la PC
# ------------------------------------------------------------------------
# Cada semana mueve todo el contenido de "Mi unidad" de Google Drive (solo archivos de su propiedad)
# a  Documentos\PLATAFORMA DE PROYECTOS\AAAA-MM-DD - Descarga semanal de Google Drive\
# respetando las carpetas originales, y deja en Drive solo las carpetas vacías.
# NUNCA mueve los ENTREGABLES: toda carpeta o archivo cuyo nombre diga "entregable" se queda en Drive
# (por ejemplo "SMCI - Reporte Mensual de Avances - Julio 2026 - Paquete entregable").
# Los archivos movidos quedan una semana en la papelera de Drive (para recuperarlos si hiciera falta).
# La descarga siguiente primero COPIA a la PC todo lo que haya en la papelera (también lo que usted
# haya borrado a mano en Drive) y solo después la vacía; si la copia falla, no la vacía.
#
# Instalar (una sola vez):  ejecute "Instalar-descarga-semanal.cmd"  (o este script con -Instalar).
# Descargar ahora a mano:   ejecute este script sin parámetros.

param([switch]$Instalar)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$App    = Join-Path $env:LOCALAPPDATA 'PlataformaProyectos'
$Script = Join-Path $App 'PlataformaDeProyectos.ps1'
$Rclone = Join-Path $App 'rclone.exe'
$Marca  = Join-Path $App 'ultima-descarga.txt'
$Docs   = [Environment]::GetFolderPath('MyDocuments')
if (-not $Docs) { $Docs = Join-Path $HOME 'Documents' }
$Base   = Join-Path $Docs 'PLATAFORMA DE PROYECTOS'
$Remoto = 'gdrive'
$Tarea  = 'Plataforma de Proyectos - Descarga semanal de Google Drive'

New-Item -ItemType Directory -Force -Path $App, $Base | Out-Null

function Escribir($texto, $color = 'Gray') { Write-Host $texto -ForegroundColor $color }

function Asegurar-Rclone {
  if (Test-Path $Rclone) { return }
  Escribir 'Descargando la herramienta de copia (rclone)...'
  $zip = Join-Path $App 'rclone.zip'
  Invoke-WebRequest -UseBasicParsing 'https://downloads.rclone.org/rclone-current-windows-amd64.zip' -OutFile $zip
  $tmp = Join-Path $App 'rclone-tmp'
  if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
  Expand-Archive $zip -DestinationPath $tmp -Force
  Copy-Item (Get-ChildItem $tmp -Recurse -Filter rclone.exe | Select-Object -First 1).FullName $Rclone
  Remove-Item $tmp, $zip -Recurse -Force
}

function Esta-Configurado {
  $ErrorActionPreference = 'Continue'   # rclone avisa por stderr cuando aún no hay configuración
  [bool](& $Rclone listremotes 2>$null | Where-Object { $_ -eq "${Remoto}:" })
}

function Configurar-Drive {
  Escribir ''
  Escribir 'Se abrirá el navegador: ingrese con su cuenta de Google y pulse "Permitir".' 'Yellow'
  Escribir '(La clave nunca se escribe aquí; queda guardada solo en esta PC.)' 'Yellow'
  & $Rclone config create $Remoto drive scope=drive | Out-Null
  if (-not (Esta-Configurado)) { throw 'No se pudo conectar con Google Drive. Vuelva a ejecutar el instalador.' }
}

# Interruptor de la app (Administración → Respaldos): si está desactivada, no se descarga ni se borra nada.
function Descarga-Activa {
  $url = 'https://awzuhwyrukxzzdbcocer.supabase.co/rest/v1/rpc/descarga_semanal_activa'
  $key = 'sb_publishable_6eOTdoTgpWw4wOVTKy9nLg_O_WKcsu-'
  $regs = Join-Path $Base '_Registro de descargas'
  New-Item -ItemType Directory -Force -Path $regs | Out-Null
  $aviso = Join-Path $regs 'estado.txt'
  try {
    $activa = Invoke-RestMethod -Method Post -Uri $url -Headers @{ apikey = $key; Authorization = "Bearer $key" } -ContentType 'application/json' -Body '{}'
  } catch {
    $m = (Get-Date -Format 's') + '  No se pudo consultar si la descarga está activa (sin internet o app no disponible). No se descargó nada; se intentará la próxima semana.'
    Add-Content -Path $aviso -Value $m; Escribir $m 'Yellow'; return $false
  }
  if ($activa -ne $true) {
    $m = (Get-Date -Format 's') + '  Descarga semanal DESACTIVADA en la app: no se descargó ni se borró nada de Google Drive.'
    Add-Content -Path $aviso -Value $m; Escribir $m 'Yellow'; return $false
  }
  return $true
}

function Descargar {
  $ErrorActionPreference = 'Continue'
  if (-not (Descarga-Activa)) { return }
  $hoy  = Get-Date -Format 'yyyy-MM-dd'
  $dest = Join-Path $Base "$hoy - Descarga semanal de Google Drive"
  $regs = Join-Path $Base '_Registro de descargas'
  New-Item -ItemType Directory -Force -Path $regs | Out-Null
  $log  = Join-Path $regs "$hoy.log"

  # 1) Papelera de Drive: ANTES de vaciarla se copia a la PC todo lo que tenga, para que nada se pierda.
  #    Lo que ya se descargó la semana anterior (idéntico) no se vuelve a copiar.
  #    Si la copia falla, la papelera NO se vacía y se reintenta la próxima semana.
  #    En la primera descarga no se toca la papelera.
  if (Test-Path $Marca) {
    $papelera = Join-Path $Base "$hoy - Papelera de Google Drive (copia antes de vaciar)"
    $anterior = Get-ChildItem $Base -Directory | Where-Object { $_.Name -like '*- Descarga semanal de Google Drive' -and $_.Name -lt $hoy } |
                Sort-Object Name -Descending | Select-Object -First 1
    $comparar = @(); if ($anterior) { $comparar = @('--compare-dest', $anterior.FullName) }
    Escribir "Copiando la papelera de Drive a: $papelera" 'Cyan'
    & $Rclone copy "${Remoto}:" $papelera --drive-trashed-only --drive-auth-owner-only --drive-skip-shortcuts `
        --drive-export-formats 'docx,xlsx,pptx,pdf,svg' @comparar `
        --transfers 4 --retries 5 --low-level-retries 20 --log-file $log --log-level INFO
    $copiaPapelera = $LASTEXITCODE
    if ($copiaPapelera -eq 0) {
      if (Test-Path $papelera) {
        $n = (Get-ChildItem $papelera -Recurse -File).Count
        if ($n -eq 0) { Remove-Item $papelera -Recurse -Force } else { Escribir "Papelera copiada: $n archivo(s) en $papelera" 'Green' }
      }
      Escribir 'Vaciando la papelera de Drive (todo ya está en la PC)...'
      & $Rclone cleanup "${Remoto}:" --log-file $log --log-level INFO
    } else {
      Escribir "No se pudo copiar toda la papelera (código $copiaPapelera): NO se vació, para no perder nada. Detalle en: $log" 'Yellow'
    }
  }

  # 2) Mover todo a la PC. Los documentos de Google se guardan como Word, Excel, PowerPoint o PDF.
  #    Los ENTREGABLES se quedan en Drive: se excluye toda carpeta o archivo con "entregable" en el nombre.
  Escribir "Descargando Google Drive a: $dest (los entregables se quedan en Drive)" 'Cyan'
  & $Rclone move "${Remoto}:" $dest `
      --drive-auth-owner-only --drive-skip-shortcuts --drive-use-trash=true `
      --ignore-case --exclude '*entregable*/**' --exclude '*entregable*' `
      --drive-export-formats 'docx,xlsx,pptx,pdf,svg' `
      --transfers 4 --retries 5 --low-level-retries 20 `
      --log-file $log --log-level INFO --progress
  $codigo = $LASTEXITCODE

  # 3) Lista de lo descargado, para ubicar fácil cada respaldo.
  if (Test-Path $dest) {
    $archivos = Get-ChildItem $dest -Recurse -File | Where-Object { $_.Name -notlike '00 - LISTA*' }
    $lineas = @("Descarga semanal de Google Drive - $hoy", "Archivos: $($archivos.Count)", '',
      'Carpeta / archivo                                                  Tamaño     Última modificación', ('-' * 100))
    $lineas += $archivos | Sort-Object FullName | ForEach-Object {
      $rel = $_.FullName.Substring($dest.Length + 1)
      '{0,-66} {1,9:N0} KB  {2:yyyy-MM-dd HH:mm}' -f $rel, [math]::Ceiling($_.Length / 1KB), $_.LastWriteTime }
    $lineas | Set-Content -Encoding UTF8 (Join-Path $dest '00 - LISTA DE ARCHIVOS DESCARGADOS.txt')
    Escribir "Listo: $($archivos.Count) archivo(s) en $dest" 'Green'
  } else {
    Escribir 'No había archivos nuevos en Google Drive esta semana.' 'Green'
  }
  if ($codigo -ne 0) {
    Escribir "Algunos archivos no se pudieron mover (siguen en Drive y se intentarán la próxima semana). Detalle en: $log" 'Yellow'
  }
  Set-Content -Path $Marca -Value (Get-Date -Format 's')
}

function Programar-Tarea {
  $accion   = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Script`""
  $cuando   = New-ScheduledTaskTrigger -Weekly -DaysOfWeek (Get-Date).DayOfWeek -At '18:00'
  $opciones = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 8)
  Register-ScheduledTask -TaskName $Tarea -Action $accion -Trigger $cuando -Settings $opciones `
    -Description 'Mueve el contenido de Google Drive a Documentos\PLATAFORMA DE PROYECTOS cada semana.' -Force | Out-Null
  Escribir "Programado: todos los $((Get-Culture).DateTimeFormat.GetDayName((Get-Date).DayOfWeek)) a las 18:00 (si la PC está apagada, se hace al encenderla)." 'Green'
}

try {
  if ($Instalar) {
    Escribir '=== Plataforma de Proyectos: descarga semanal de Google Drive ===' 'Cyan'
    Escribir ''
    Escribir 'Esto MOVERÁ a su PC todo lo que es de su propiedad en "Mi unidad" de Google Drive, cada semana:' 'Yellow'
    Escribir "  destino: $Base"
    Escribir '  - En Drive quedan las carpetas vacías (los respaldos mensuales de la app siguen funcionando).'
    Escribir '  - Lo movido pasa a la papelera de Drive y se vacía en la descarga siguiente (una semana para recuperar).'
    Escribir '  - OJO: los archivos de carpetas que comparte con otras personas también dejarán de estar para ellas.'
    Escribir '  - Lo "Compartido conmigo" (de otros dueños) no se toca.'
    Escribir '  - Puede activarla o desactivarla cuando quiera en la app: Administración → Respaldos.'
    Escribir ''
    if ((Read-Host 'Escriba S y pulse Enter para continuar') -notmatch '^[sS]') { Escribir 'Cancelado. No se hizo ningún cambio.'; exit 0 }
    if ($PSCommandPath -and ($PSCommandPath -ne $Script)) { Copy-Item $PSCommandPath $Script -Force }
    Asegurar-Rclone
    if (-not (Esta-Configurado)) { Configurar-Drive }
    Programar-Tarea
    Escribir ''
    Escribir 'Primera descarga (hoy):' 'Cyan'
    Descargar
    Start-Process explorer.exe $Base
  } else {
    Asegurar-Rclone
    if (-not (Esta-Configurado)) { throw 'Falta conectar Google Drive: ejecute Instalar-descarga-semanal.cmd' }
    Descargar
  }
} catch {
  $msg = "Error: $($_.Exception.Message)"
  Escribir $msg 'Red'
  Add-Content -Path (Join-Path $Base '_ERROR - leer.txt') -Value ("{0}  {1}" -f (Get-Date -Format 's'), $msg)
  exit 1
}
