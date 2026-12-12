# Ejecutar en PowerShell, dentro de C:\Users\ordon\proyecto-abd
# Citus 12.1 no propaga CREATE DATABASE: hay que crear la base y la extension
# en el coordinador y en cada worker. Despues se registran los workers (paso 2).
foreach ($c in "citus-coordinator","citus-worker1","citus-worker2") {
  docker compose exec -T $c psql -U postgres -c "CREATE DATABASE oltp_cine_taquilla;"
  docker compose exec -T $c psql -U postgres -d oltp_cine_taquilla -c "CREATE EXTENSION IF NOT EXISTS citus;"
}
# Paso 2: registrar los workers dentro de la nueva base
docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla -c "SELECT citus_add_node('citus-worker1', 5432);"
docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla -c "SELECT citus_add_node('citus-worker2', 5432);"
docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla -c "SELECT * FROM citus_get_active_worker_nodes();"
