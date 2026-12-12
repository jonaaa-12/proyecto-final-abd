SET LINESIZE 200 PAGESIZE 100
COLUMN proceso FORMAT A35
COLUMN mensaje FORMAT A60
EXEC dwh_cine.sp_etl_fact_experiencia_resenas
SELECT proceso, estado, filas, SUBSTR(mensaje,1,60) mensaje FROM dwh_cine.etl_log WHERE log_id = (SELECT MAX(log_id) FROM dwh_cine.etl_log);
SELECT resena_id, calificacion, num_tags, longitud_comentario FROM dwh_cine.fact_experiencia_resenas WHERE resena_id = 15001;
SELECT COUNT(*) total_resenas_dwh FROM dwh_cine.fact_experiencia_resenas;
EXIT
