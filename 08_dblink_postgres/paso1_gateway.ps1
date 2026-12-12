# Paso 1: levanta el gateway ODBC, crea vistas en Postgres y el DB Link LNK_PG en el DWH.
# Uso (desde C:\Users\ordon\proyecto-abd):  powershell -ExecutionPolicy Bypass -File .\08_dblink_postgres\paso1_gateway.ps1
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_paso1.log"
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
"--- docker compose up gateway-pg (la primera vez descarga ~5 GB) ---" | Tee-Object -FilePath $log -Append
docker compose up -d --no-deps gateway-pg 2>&1 | Tee-Object -FilePath $log -Append
Start-Sleep -Seconds 15
"--- logs gateway ---" | Tee-Object -FilePath $log -Append
docker compose logs --tail 20 gateway-pg 2>&1 | Tee-Object -FilePath $log -Append
"--- vistas Postgres ---" | Tee-Object -FilePath $log -Append
Get-Content .\08_dblink_postgres\01_pg_vistas_dwh.sql -Raw | docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla 2>&1 | Tee-Object -FilePath $log -Append
"--- DB Link en DWH ---" | Tee-Object -FilePath $log -Append
Get-Content .\08_dblink_postgres\02_dwh_link_pg.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1 | Tee-Object -FilePath $log -Append
"== FIN ==" | Tee-Object -FilePath $log -Append
