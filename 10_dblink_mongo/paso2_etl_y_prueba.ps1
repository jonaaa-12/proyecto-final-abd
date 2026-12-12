# Paso 2: los 15 ETL leen Postgres y Mongo por DB Link; prueba incremental insertando una resena nueva en Mongo.
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_paso2.log"
function Paso($t, [scriptblock]$c) { "`n##### $t #####" | Tee-Object -FilePath $log -Append; & $c 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append }
"== $(Get-Date) ==" | Out-File $log -Encoding utf8
Paso "recompilar ETL (src_* por DB Link)" { Get-Content .\10_dblink_mongo\03_etl_con_dblink_mongo.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 }
Paso "ejecutar 15 ETL" { Get-Content .\08_dblink_postgres\04_correr_etl.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 }
Paso "insertar resena nueva en Mongo" { 'db.getSiblingDB("oltp_cine_experiencia").resenas_peliculas.insertOne({resena_id: 15001, pelicula_id: 9, complejo_id: 7, cliente_id: 4147, calificacion_1_5: 5, comentario: "Prueba de carga incremental por DB Link", tags: ["prueba","dblink"], fecha_resena: new Date()})' | docker compose exec -T mongo mongosh --quiet }
Paso "ETL incremental de resenas" { Get-Content .\10_dblink_mongo\05_prueba_incremental.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s system/Oracle123@//localhost/FREEPDB1 }
"`n== FIN ==" | Tee-Object -FilePath $log -Append
