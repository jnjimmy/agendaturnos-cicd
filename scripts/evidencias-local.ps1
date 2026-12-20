# =====================================================================
# AgendaTurnos - Evidencia local (Docker Desktop + Docker Compose)
# Ejecuta, en orden, los comandos del informe y guarda cada salida en evidencias\.
# Uso (desde la raíz del proyecto, en PowerShell):
#   powershell -ExecutionPolicy Bypass -File .\scripts\evidencias-local.ps1
# En cada pausa: toma la captura de la ventana (Win + Shift + S) y presiona Enter.
# =====================================================================

$ErrorActionPreference = "Continue"
$contenedor = "agendaturnos"
$base = "http://localhost:8080"

function Etapa($numero, $titulo) {
    Clear-Host
    $hora = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "=====================================================================" -ForegroundColor Cyan
    Write-Host " ETAPA $numero - $titulo" -ForegroundColor Cyan
    Write-Host " Hora local: $hora" -ForegroundColor Cyan
    Write-Host "=====================================================================" -ForegroundColor Cyan
    Write-Host ""
    return $hora
}

# Ejecuta un comando con cmd para unir stdout y stderr sin errores de PowerShell,
# lo muestra en pantalla y lo guarda en un archivo de texto UTF-8.
function Ejecutar($comando, $archivo, $hora) {
    Write-Host "PS> $comando" -ForegroundColor Yellow
    $salida = cmd /c "$comando 2>&1" | Out-String
    Write-Host $salida
    "# $hora`r`n# $comando`r`n$salida" | Out-File -FilePath $archivo -Encoding utf8 -Append
}

function Pausa($mensaje) {
    Write-Host ""
    Write-Host ">> $mensaje" -ForegroundColor Green
    Read-Host ">> Presiona Enter para continuar" | Out-Null
}

New-Item -ItemType Directory -Force -Path evidencias\despliegue, evidencias\metricas, evidencias\logs | Out-Null
Remove-Item evidencias\despliegue\*.txt, evidencias\metricas\*.txt, evidencias\logs\*.txt -ErrorAction SilentlyContinue

# --- Etapa 1: levantar el servicio -----------------------------------
$h = Etapa 1 "Levantar el servicio (docker compose up -d)"
Write-Host "PS> docker compose up -d --build" -ForegroundColor Yellow
docker compose up -d --build
"# $h`r`n# docker compose up -d --build (ejecutado; ver captura)" | Out-File evidencias\despliegue\01_compose_up.txt -Encoding utf8
Pausa "Captura 1: salida de docker compose up -d"

# --- Etapa 2: estado del contenedor ----------------------------------
$h = Etapa 2 "Estado del contenedor (docker compose ps)"
Write-Host "Esperando estado healthy..." -ForegroundColor Yellow
for ($i = 1; $i -le 30; $i++) {
    $estado = (docker inspect --format "{{.State.Health.Status}}" $contenedor).Trim()
    Write-Host "Intento ${i}: $estado"
    if ($estado -eq "healthy") { break }
    Start-Sleep -Seconds 3
}
Write-Host ""
Ejecutar "docker compose ps" "evidencias\despliegue\02_compose_ps.txt" $h
Pausa "Captura 2: docker compose ps con STATUS (healthy)"

# --- Etapa 3: medición 1 (recién iniciado) ---------------------------
$h = Etapa 3 "Medición 1 - servicio recién iniciado (docker stats --no-stream)"
Ejecutar "docker stats --no-stream" "evidencias\metricas\medicion_1_recien_iniciado.txt" $h
Pausa "Captura 3: medición 1"

# --- Etapa 4: 20 solicitudes + medición 2 ----------------------------
$h = Etapa 4 "20 solicitudes a la página principal + Medición 2"
$lineas = @()
1..20 | ForEach-Object {
    $codigo = curl.exe -s -o NUL -w "%{http_code}" "$base/"
    $linea = "Solicitud {0,2} -> GET / -> HTTP {1}" -f $_, $codigo
    Write-Host $linea
    $lineas += $linea
}
"# $h`r`n" + ($lineas -join "`r`n") | Out-File evidencias\metricas\solicitudes_20.txt -Encoding utf8
Write-Host ""
$h2 = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
Write-Host "Medición 2 ($h2):" -ForegroundColor Cyan
Ejecutar "docker stats --no-stream" "evidencias\metricas\medicion_2_post_20_solicitudes.txt" $h2
Pausa "Captura 4: las 20 respuestas HTTP y la medición 2"

# --- Etapa 5: reposo + medición 3 ------------------------------------
$h = Etapa 5 "Reposo de 120 segundos sin solicitudes + Medición 3"
for ($s = 120; $s -gt 0; $s -= 10) {
    Write-Host "Esperando sin nuevas solicitudes... $s s restantes"
    Start-Sleep -Seconds 10
}
$h3 = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
Write-Host ""
Write-Host "Medición 3 ($h3):" -ForegroundColor Cyan
Ejecutar "docker stats --no-stream" "evidencias\metricas\medicion_3_reposo.txt" $h3
Pausa "Captura 5: medición 3"

# --- Etapa 6: accesos controlados ------------------------------------
$h = Etapa 6 "Accesos controlados: /, /verificacion.html y ruta inexistente"
Ejecutar "curl.exe -s -o NUL -w ""GET /                  -> HTTP %{http_code}\n"" $base/" "evidencias\logs\accesos_controlados.txt" $h
Ejecutar "curl.exe -s -o NUL -w ""GET /verificacion.html -> HTTP %{http_code}\n"" $base/verificacion.html" "evidencias\logs\accesos_controlados.txt" $h
Ejecutar "curl.exe -s -o NUL -w ""GET /ruta-inexistente  -> HTTP %{http_code}\n"" $base/ruta-inexistente" "evidencias\logs\accesos_controlados.txt" $h
Pausa "Captura 6: códigos HTTP de los tres accesos"

# --- Etapa 7: respuesta de la ruta de verificación -------------------
$h = Etapa 7 "Respuesta de la ruta de verificación (curl -i)"
Ejecutar "curl.exe -s -i $base/verificacion.html" "evidencias\despliegue\03_verificacion_respuesta.txt" $h
Pausa "Captura 7: respuesta HTTP 200 con ESTADO: OK"

# --- Etapa 8: logs del contenedor ------------------------------------
$h = Etapa 8 "Logs del contenedor (docker logs $contenedor)"
Ejecutar "docker logs $contenedor" "evidencias\logs\docker_logs.txt" $h
Pausa "Captura 8: docker logs (si no cabe, toma dos capturas subiendo y bajando)"

# --- Etapa 9: capturas del navegador ---------------------------------
$h = Etapa 9 "Capturas del navegador"
Write-Host "El servicio sigue arriba para las capturas de:"
Write-Host "  $base"
Write-Host "  $base/verificacion.html"
Pausa "Cuando las capturas del navegador estén listas, presiona Enter para apagar el servicio"

# --- Etapa 10: apagado limpio ----------------------------------------
$h = Etapa 10 "Detener y eliminar contenedores (docker compose down)"
Write-Host "PS> docker compose down" -ForegroundColor Yellow
docker compose down
Ejecutar "docker compose ps" "evidencias\despliegue\04_compose_down.txt" $h
Write-Host ""
Compress-Archive -Path evidencias\despliegue\*.txt, evidencias\metricas\*.txt, evidencias\logs\*.txt -DestinationPath evidencias-local.zip -Force
Write-Host "Listo. Salidas guardadas en evidencias\ y comprimidas en evidencias-local.zip" -ForegroundColor Green
Pausa "Captura 9: docker compose down"
