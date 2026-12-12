-- Usuario bi_cine: debe leer las vistas y NO tocar las tablas del DWH.
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE n NUMBER; n_ok NUMBER := 0; n_ko NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Seguridad del usuario BI =====');
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM dwh_cine.v_rpt1_ingresos_pelicula' INTO n;
  n_ok := n_ok + 1; DBMS_OUTPUT.PUT_LINE('[OK]    bi_cine lee V_RPT1 (' || n || ' filas)');
  BEGIN EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM dwh_cine.fact_venta_taquilla' INTO n;
        n_ko := n_ko + 1; DBMS_OUTPUT.PUT_LINE('[FALLA] bi_cine puede leer la tabla de hechos');
  EXCEPTION WHEN OTHERS THEN n_ok := n_ok + 1; DBMS_OUTPUT.PUT_LINE('[OK]    bi_cine NO puede leer FACT_VENTA_TAQUILLA (' || SQLERRM || ')'); END;
  BEGIN EXECUTE IMMEDIATE 'DELETE FROM dwh_cine.dim_complejo';
        n_ko := n_ko + 1; DBMS_OUTPUT.PUT_LINE('[FALLA] bi_cine puede borrar dimensiones'); ROLLBACK;
  EXCEPTION WHEN OTHERS THEN n_ok := n_ok + 1; DBMS_OUTPUT.PUT_LINE('[OK]    bi_cine NO puede borrar DIM_COMPLEJO (' || SQLERRM || ')'); END;
  BEGIN EXECUTE IMMEDIATE 'BEGIN dwh_cine.sp_etl_hechos; END;';
        n_ko := n_ko + 1; DBMS_OUTPUT.PUT_LINE('[FALLA] bi_cine puede ejecutar ETL');
  EXCEPTION WHEN OTHERS THEN n_ok := n_ok + 1; DBMS_OUTPUT.PUT_LINE('[OK]    bi_cine NO puede ejecutar los ETL (' || SQLERRM || ')'); END;
  DBMS_OUTPUT.PUT_LINE('RESUMEN SEGURIDAD: OK=' || n_ok || ' FALLAS=' || n_ko);
END;
/
EXIT
