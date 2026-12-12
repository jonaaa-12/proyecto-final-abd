Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_diag.log"
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
Get-Content .\10_dblink_mongo\04_diagnostico.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s dwh_cine/Dwh12345@//localhost/FREEPDB1 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
"--- logs gateway-mongo ---" | Tee-Object -FilePath $log -Append
docker compose logs --tail 15 gateway-mongo 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
"--- logs mongo-fdw ---" | Tee-Object -FilePath $log -Append
docker compose logs --tail 15 mongo-fdw 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
"== FIN ==" | Tee-Object -FilePath $log -Append
