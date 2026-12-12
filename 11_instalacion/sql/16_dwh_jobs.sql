SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
-- Oracle Jobs (DBMS_SCHEDULER) del DWH_CINE. Ejecutar como SYSTEM.
ALTER SESSION SET CURRENT_SCHEMA = dwh_cine;
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(job_name => 'dwh_cine.JOB_ETL_DIMENSIONES', job_type => 'STORED_PROCEDURE', job_action => 'dwh_cine.sp_etl_dimensiones',
    repeat_interval => 'FREQ=MINUTELY;INTERVAL=30', enabled => TRUE, comments => 'ETL de las 10 dimensiones cada 30 minutos');
  DBMS_SCHEDULER.CREATE_JOB(job_name => 'dwh_cine.JOB_ETL_HECHOS', job_type => 'STORED_PROCEDURE', job_action => 'dwh_cine.sp_etl_hechos',
    repeat_interval => 'FREQ=MINUTELY;INTERVAL=10', enabled => TRUE, comments => 'ETL incremental de los 5 hechos cada 10 minutos');
END;
/
EXIT
