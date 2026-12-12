Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_fix_citus.log"
Get-Content .\09_pruebas\fix_citus_consultas.sql -Raw | docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log
