# Paso 3: prueba de carga incremental por DB Link (Postgres -> Oracle DWH).
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_paso3.log"
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
"UPDATE ordenes_taquilla SET fecha_modificacion = now() WHERE orden_taquilla_id = (SELECT min(orden_taquilla_id) FROM ordenes_taquilla) RETURNING complejo_id, orden_taquilla_id;" | docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla 2>&1 | Tee-Object -FilePath $log -Append
Get-Content .\08_dblink_postgres\05_prueba_incremental.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 2>&1 | Tee-Object -FilePath $log -Append
"== FIN ==" | Tee-Object -FilePath $log -Append
