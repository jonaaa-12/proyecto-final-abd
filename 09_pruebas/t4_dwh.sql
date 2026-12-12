SET LINESIZE 220 PAGESIZE 200 FEEDBACK OFF
COLUMN proceso FORMAT A35
COLUMN mensaje FORMAT A70
COLUMN job_name FORMAT A25
COLUMN tabla FORMAT A28
PROMPT ===== T4 DWH: DB Link Oracle -> Oracle (LNK_OLTP_ORACLE) =====
SELECT COUNT(*) funciones_oltp FROM funciones@lnk_oltp_oracle;
PROMPT ===== T4 DWH: DB Link Oracle -> Postgres (LNK_PG via DG4ODBC) =====
SELECT COUNT(*) clientes_pg FROM src_clientes;
SELECT COUNT(*) boletos_pg FROM src_taquilla;
PROMPT ===== T4 DWH: DB Link Oracle -> MongoDB (LNK_MONGO via DG4ODBC + mongo_fdw) =====
SELECT COUNT(*) resenas_mongo FROM src_resenas;
SELECT COUNT(*) promociones_mongo FROM src_promociones;
PROMPT ===== T4 DWH: tablas externas (respaldo CSV) =====
SELECT COUNT(*) resenas_csv FROM ext_resenas;
PROMPT ===== T4 DWH: ejecutar los 15 ETL =====
EXEC sp_etl_dimensiones
EXEC sp_etl_hechos
PROMPT ===== T4 DWH: bitacora de esta corrida (todo debe ser EXITO) =====
SELECT proceso, estado, filas, SUBSTR(mensaje,1,70) mensaje FROM etl_log WHERE inicio > SYSTIMESTAMP - INTERVAL '5' MINUTE ORDER BY log_id;
SELECT COUNT(*) errores_ultima_hora FROM etl_log WHERE estado = 'ERROR' AND inicio > SYSTIMESTAMP - INTERVAL '1' HOUR;
PROMPT ===== T4 DWH: objetos invalidos (debe salir 0) =====
SELECT COUNT(*) invalidos FROM user_objects WHERE status <> 'VALID';
PROMPT ===== T4 DWH: watermarks =====
SELECT proceso, ultimo_valor FROM etl_watermark ORDER BY 1;
PROMPT ===== T4 DWH: jobs =====
SELECT job_name, enabled, state, TO_CHAR(last_start_date,'YYYY-MM-DD HH24:MI') ultimo, run_count, failure_count FROM user_scheduler_jobs;
PROMPT ===== T4 DWH: filas por tabla =====
SELECT 'dim_tiempo' tabla, COUNT(*) n FROM dim_tiempo UNION ALL SELECT 'dim_complejo', COUNT(*) FROM dim_complejo UNION ALL
SELECT 'dim_sala', COUNT(*) FROM dim_sala UNION ALL SELECT 'dim_distribuidora', COUNT(*) FROM dim_distribuidora UNION ALL
SELECT 'dim_pelicula', COUNT(*) FROM dim_pelicula UNION ALL SELECT 'dim_empleado', COUNT(*) FROM dim_empleado UNION ALL
SELECT 'dim_proveedor', COUNT(*) FROM dim_proveedor UNION ALL SELECT 'dim_producto_dulceria', COUNT(*) FROM dim_producto_dulceria UNION ALL
SELECT 'dim_cliente', COUNT(*) FROM dim_cliente UNION ALL SELECT 'dim_membresia', COUNT(*) FROM dim_membresia UNION ALL
SELECT 'dim_promocion', COUNT(*) FROM dim_promocion UNION ALL SELECT 'fact_venta_taquilla', COUNT(*) FROM fact_venta_taquilla UNION ALL
SELECT 'fact_venta_dulceria', COUNT(*) FROM fact_venta_dulceria UNION ALL SELECT 'fact_ocupacion_funcion', COUNT(*) FROM fact_ocupacion_funcion UNION ALL
SELECT 'fact_compras_inventario', COUNT(*) FROM fact_compras_inventario UNION ALL SELECT 'fact_experiencia_resenas', COUNT(*) FROM fact_experiencia_resenas;
EXIT
