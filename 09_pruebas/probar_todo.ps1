# Prueba integral del proyecto. Uso (desde C:\Users\ordon\proyecto-abd):
#   powershell -ExecutionPolicy Bypass -File .\09_pruebas\probar_todo.ps1
Set-Location (Split-Path $PSScriptRoot -Parent)
$ErrorActionPreference = "Continue"
$log = Join-Path $PSScriptRoot "resultado_pruebas.log"
function Paso($titulo, [scriptblock]$cmd) {
  "`n################ $titulo ################" | Tee-Object -FilePath $log -Append
  & $cmd 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
}
"== Pruebas $(Get-Date) ==" | Out-File $log -Encoding utf8
Paso "T0 CONTENEDORES" { docker compose ps --format "table {{.Service}}\t{{.State}}\t{{.Status}}" }
Paso "T1 OLTP ORACLE" { Get-Content .\09_pruebas\t1_oltp_oracle.sql -Raw | docker compose exec -T oracle-oltp sqlplus -s cine_oltp/Cine123@//localhost/FREEPDB1 }
Paso "T2 CITUS" { Get-Content .\09_pruebas\t2_citus.sql -Raw | docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla }
Paso "T3 MONGO" { Get-Content .\09_pruebas\t3_mongo.js -Raw | docker compose exec -T mongo mongosh --quiet }
Paso "T3b EXTRACTOR (ultimas lineas)" { docker compose logs --tail 10 extractor }
Paso "T3c GATEWAYS (ultimas lineas)" { docker compose logs --tail 3 gateway-pg; docker compose logs --tail 3 gateway-mongo }
Paso "T3d PUENTE MONGO (mongo_fdw)" { "SELECT count(*) resenas FROM v_dwh_resenas; SELECT count(*) promociones FROM v_dwh_promociones;" | docker compose exec -T mongo-fdw psql -U postgres -d mongo_bridge }
Paso "T4 DWH" { Get-Content .\09_pruebas\t4_dwh.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s dwh_cine/Dwh12345@//localhost/FREEPDB1 }
Paso "T5 BI" { Get-Content .\09_pruebas\t5_bi.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s bi_cine/Bi12345@//localhost/FREEPDB1 }
"`n== FIN ==" | Tee-Object -FilePath $log -Append
