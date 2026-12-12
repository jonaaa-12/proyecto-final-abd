# Paso 1: construye el puente mongo-fdw, levanta gateway-mongo y crea LNK_MONGO en el DWH.
# Uso (desde C:\Users\ordon\proyecto-abd): powershell -ExecutionPolicy Bypass -File .\10_dblink_mongo\paso1_mongo_link.ps1
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_paso1.log"
function Paso($t, [scriptblock]$c) { "`n##### $t #####" | Tee-Object -FilePath $log -Append; & $c 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append }
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
Paso "build + up mongo-fdw y gateway-mongo" { docker compose up -d --build --no-deps mongo-fdw gateway-mongo }
Start-Sleep -Seconds 20
Paso "puente: extension y conteos desde Mongo" { "SELECT extname, extversion FROM pg_extension WHERE extname='mongo_fdw'; SELECT count(*) resenas FROM v_dwh_resenas; SELECT count(*) promociones FROM v_dwh_promociones; SELECT * FROM v_dwh_resenas LIMIT 3;" | docker compose exec -T mongo-fdw psql -U postgres -d mongo_bridge }
Paso "logs gateway-mongo" { docker compose logs --tail 5 gateway-mongo }
Paso "DB Link LNK_MONGO en el DWH" { Get-Content .\10_dblink_mongo\02_dwh_link_mongo.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 }
"`n== FIN ==" | Tee-Object -FilePath $log -Append
