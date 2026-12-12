SET LINESIZE 200 PAGESIZE 100
COLUMN proceso FORMAT A35
COLUMN mensaje FORMAT A80
EXEC dwh_cine.sp_etl_dimensiones
EXEC dwh_cine.sp_etl_hechos
SELECT proceso, estado, filas, SUBSTR(mensaje,1,80) mensaje FROM dwh_cine.etl_log WHERE inicio > SYSTIMESTAMP - INTERVAL '10' MINUTE ORDER BY log_id;
EXIT
