\echo ===== T2 CITUS: nodos activos =====
SELECT * FROM citus_get_active_worker_nodes();
\echo ===== T2 CITUS: tablas distribuidas / referencia =====
SELECT table_name, citus_table_type, distribution_column, shard_count FROM citus_tables ORDER BY 1;
\echo ===== T2 CITUS: conteos =====
SELECT 'clientes' t, count(*) FROM clientes UNION ALL SELECT 'membresias_vip', count(*) FROM membresias_vip UNION ALL
SELECT 'ordenes_taquilla', count(*) FROM ordenes_taquilla UNION ALL SELECT 'detalle_boletos', count(*) FROM detalle_boletos UNION ALL
SELECT 'ordenes_dulceria', count(*) FROM ordenes_dulceria UNION ALL SELECT 'detalle_dulceria', count(*) FROM detalle_dulceria;
\echo ===== T2 CITUS: procedimientos y funciones sp_* =====
SELECT proname, CASE prokind WHEN 'f' THEN 'FUNCTION' ELSE 'PROCEDURE' END tipo FROM pg_proc WHERE proname LIKE 'sp\_%' ORDER BY 1;
\echo ===== T2 CITUS: prueba sp_cliente_insertar + sp_cliente_consultar (con ROLLBACK) =====
BEGIN;
SELECT sp_cliente_insertar(1, 'Cliente Prueba', 'prueba.tester@demo.hn', 'M', DATE '2000-01-01') AS nuevo_id;
SELECT cliente_id, nombre FROM sp_cliente_consultar(1, 'prueba.tester');
ROLLBACK;
\echo ===== T2 CITUS: vistas para el DB Link =====
SELECT 'v_dwh_clientes' v, count(*) FROM v_dwh_clientes UNION ALL SELECT 'v_dwh_taquilla', count(*) FROM v_dwh_taquilla;
