# Paso 2: recompila los ETL leyendo Postgres por DB Link y los ejecuta.
# Uso:  powershell -ExecutionPolicy Bypass -File .\08_dblink_postgres\paso2_etl.ps1
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_paso2.log"
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
Get-Content .\08_dblink_postgres\03_etl_con_dblink.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1 | Tee-Object -FilePath $log -Append
Get-Content .\08_dblink_postgres\04_correr_etl.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1 | Tee-Object -FilePath $log -Append
"== FIN ==" | Tee-Object -FilePath $log -Append
