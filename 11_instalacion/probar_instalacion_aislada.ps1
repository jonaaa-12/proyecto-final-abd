# Prueba la instalacion desde cero SIN tocar tus datos: detiene tu proyecto, instala una copia limpia
# con otro nombre (abdtest, volumenes nuevos), la prueba y luego la borra y vuelve a levantar tu proyecto.
# Uso: powershell -ExecutionPolicy Bypass -File .\11_instalacion\probar_instalacion_aislada.ps1
Set-Location (Split-Path $PSScriptRoot -Parent)
Write-Host "Deteniendo tu proyecto (los datos se conservan en sus volumenes)..." -ForegroundColor Cyan
docker compose -p proyecto-abd stop
$env:COMPOSE_PROJECT_NAME = "abdtest"
& .\11_instalacion\instalar_todo.ps1
Copy-Item .\09_pruebas\resultado_pruebas.log .\11_instalacion\resultado_instalacion_aislada.log -ErrorAction SilentlyContinue
Write-Host "Borrando la copia de prueba abdtest..." -ForegroundColor Cyan
docker compose -p abdtest down -v
Remove-Item Env:COMPOSE_PROJECT_NAME
Write-Host "Levantando de nuevo tu proyecto..." -ForegroundColor Cyan
docker compose -p proyecto-abd up -d
Write-Host "Listo. Resultado: 11_instalacion\instalacion.log y 11_instalacion\resultado_instalacion_aislada.log" -ForegroundColor Green
