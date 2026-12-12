# =====================================================================
# Instalacion completa del Proyecto Final ABD (mini Data Warehouse cine)
# Uso, desde la carpeta raiz del proyecto (donde esta docker-compose.yml):
#   powershell -ExecutionPolicy Bypass -File .\11_instalacion\instalar_todo.ps1
# Requisitos: Docker Desktop encendido y ~25 GB libres en disco.
# Tarda entre 20 y 60 minutos la primera vez (descarga de imagenes y carga de datos).
# =====================================================================
param([switch]$SinPruebas)
$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "instalacion.log"
"== Instalacion $(Get-Date) ==" | Out-File $log -Encoding utf8
$inicio = Get-Date

function Paso($t) { "`n========== $t ==========" | Tee-Object -FilePath $log -Append | Write-Host -ForegroundColor Cyan }
function Log { process { "$_" | Tee-Object -FilePath $log -Append } }
function Leer($f) { Get-Content $f -Raw -Encoding UTF8 }
function Ora($svc, $cred, $f) { Leer $f | docker compose exec -T $svc sqlplus -s "$cred@//localhost/FREEPDB1" 2>&1 | Log }
function Psql($svc, $db, $f) { Leer $f | docker compose exec -T -e PGCLIENTENCODING=UTF8 $svc psql -U postgres -d $db 2>&1 | Log }
function Esperar($nombre, [scriptblock]$prueba, $intentos = 90) {
  Write-Host "Esperando a $nombre..." -NoNewline
  for ($i = 0; $i -lt $intentos; $i++) {
    if (& $prueba) { Write-Host " listo" -ForegroundColor Green; "$nombre listo" | Out-File $log -Append -Encoding utf8; return }
    Write-Host "." -NoNewline; Start-Sleep -Seconds 10
  }
  Write-Host " NO respondio" -ForegroundColor Red; "ERROR: $nombre no respondio" | Log
  throw "$nombre no respondio a tiempo. Revisa Docker Desktop y vuelve a ejecutar."
}
function OracleListo($svc) { $r = "SELECT 'LIS'||'TO' x FROM dual;`nEXIT" | docker compose exec -T $svc sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1; ($r -join "") -match "LISTO" }
function PgListo($svc) { docker compose exec -T $svc pg_isready -U postgres 2>&1 | Out-Null; $LASTEXITCODE -eq 0 }

Paso "0. Verificando Docker"
docker info 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Host "Docker no esta corriendo. Abre Docker Desktop, espera 'Engine running' y vuelve a ejecutar." -ForegroundColor Red; exit 1 }
$libre = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
"Espacio libre en C: $libre GB" | Log
if ($libre -lt 20) { Write-Host "AVISO: se recomiendan al menos 20 GB libres (tienes $libre GB)." -ForegroundColor Yellow }

Paso "1. Descargando imagenes y levantando contenedores (la primera vez tarda: el gateway pesa ~5 GB)"
docker compose up -d --build 2>&1 | Log
if ($LASTEXITCODE -ne 0) { Write-Host "Fallo docker compose up. Revisa el log: $log" -ForegroundColor Red; exit 1 }

Paso "2. Esperando a que las bases arranquen"
Esperar "MongoDB" { $r = docker compose exec -T mongo mongosh --quiet --eval "db.runCommand({ping:1}).ok" 2>&1; ($r -join "").Trim() -eq "1" }
foreach ($s in "citus-coordinator", "citus-worker1", "citus-worker2", "mongo-fdw") { Esperar $s { PgListo $s } }
Esperar "Oracle OLTP (1-3 min)" { OracleListo "oracle-oltp" }
Esperar "Oracle DWH (1-3 min)" { OracleListo "oracle-dwh" }

Paso "3. Postgres + Citus: base distribuida, tablas y procedimientos"
& .\02_oltp_citus\00_preparar_nodos.ps1 2>&1 | Log
Psql "citus-coordinator" "oltp_cine_taquilla" ".\02_oltp_citus\01_ddl_citus.sql"
Psql "citus-coordinator" "oltp_cine_taquilla" ".\04_procedimientos\02_citus_procs.sql"

Paso "4. Oracle OLTP: usuario, tablas y procedimientos"
Ora "oracle-oltp" "system/Oracle123" ".\11_instalacion\sql\01_oltp_usuario.sql"
Ora "oracle-oltp" "cine_oltp/Cine123" ".\11_instalacion\sql\02_oltp_ddl.sql"
Ora "oracle-oltp" "cine_oltp/Cine123" ".\11_instalacion\sql\03_oltp_procedimientos.sql"

Paso "5. MongoDB: colecciones con validadores"
Leer ".\03_oltp_mongo\01_init_mongo.js" | docker compose exec -T mongo mongosh --quiet 2>&1 | Log

Paso "6. Cargando datos de prueba en las 3 bases (5-15 min)"
docker compose run --rm generador 2>&1 | Log

Paso "7. Data Warehouse: tablas, DB Links (Oracle, Postgres, Mongo), ETL, jobs y vistas"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\10_dwh_ddl.sql"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\11_dwh_link_oracle.sql"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\12_dwh_externas.sql"
Psql "citus-coordinator" "oltp_cine_taquilla" ".\08_dblink_postgres\01_pg_vistas_dwh.sql"
Ora "oracle-dwh" "system/Oracle123" ".\08_dblink_postgres\02_dwh_link_pg.sql"
Ora "oracle-dwh" "system/Oracle123" ".\10_dblink_mongo\02_dwh_link_mongo.sql"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\15_dwh_etl.sql"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\16_dwh_jobs.sql"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\17_dwh_vistas_bi.sql"
Ora "oracle-dwh" "system/Oracle123" ".\11_instalacion\sql\18_dwh_vistas_tipadas.sql"

Paso "8. Primera carga del DWH (15 ETL)"
Ora "oracle-dwh" "system/Oracle123" ".\08_dblink_postgres\04_correr_etl.sql"

$min = [math]::Round(((Get-Date) - $inicio).TotalMinutes, 1)
Paso "Instalacion terminada en $min minutos"
if (-not $SinPruebas) {
  Paso "9. Prueba integral"
  & .\09_pruebas\probar_todo.ps1
  "Resultado de la prueba: 09_pruebas\resultado_pruebas.log" | Log
}
Write-Host "`nListo. Log completo: $log" -ForegroundColor Green
