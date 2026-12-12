-- Prueba: se "modifica" una orden en Postgres y el ETL incremental la trae por el DB Link.
SET LINESIZE 200 PAGESIZE 100
COLUMN proceso FORMAT A35
EXEC dwh_cine.sp_etl_fact_venta_taquilla
SELECT proceso, estado, filas FROM dwh_cine.etl_log WHERE log_id = (SELECT MAX(log_id) FROM dwh_cine.etl_log);
SELECT ultimo_valor FROM dwh_cine.etl_watermark WHERE proceso = 'SP_ETL_FACT_VENTA_TAQUILLA';
SELECT object_name, status FROM all_objects WHERE owner='DWH_CINE' AND status<>'VALID';
EXIT
