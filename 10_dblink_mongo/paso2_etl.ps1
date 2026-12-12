# Paso 2: recompila los ETL (Postgres y Mongo por DB Link) y los ejecuta.
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_paso2.log"
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
Get-Content .\10_dblink_mongo\03_etl_con_dblink_mongo.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
Get-Content .\08_dblink_postgres\04_correr_etl.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
"== FIN ==" | Tee-Object -FilePath $log -Append
