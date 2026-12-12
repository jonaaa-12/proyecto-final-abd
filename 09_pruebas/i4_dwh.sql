-- Pruebas del DWH (usuario dwh_cine). El script agrega antes los DEFINE con los ids QA.
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
PROMPT ===== DWH: ejecutar ETL (dimensiones y hechos) =====
EXEC sp_etl_dimensiones
EXEC sp_etl_hechos
DECLARE
  n_ok NUMBER := 0; n_ko NUMBER := 0; v NUMBER; v2 NUMBER; v3 NUMBER; s VARCHAR2(200);
  PROCEDURE chk(p_cond BOOLEAN, p_txt VARCHAR2) IS
  BEGIN IF p_cond THEN n_ok := n_ok + 1; DBMS_OUTPUT.PUT_LINE('[OK]    ' || p_txt);
        ELSE n_ko := n_ko + 1; DBMS_OUTPUT.PUT_LINE('[FALLA] ' || p_txt); END IF; END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Flujo completo: Oracle OLTP -> DWH (LNK_OLTP_ORACLE) =====');
  SELECT COUNT(*) INTO v FROM dim_pelicula WHERE pelicula_id = &qa_peli AND titulo LIKE '%(editada)' AND duracion_min = 100;
  chk(v = 1, 'DIM_PELICULA tiene la pelicula QA con el titulo editado (dimension volatil)');
  SELECT COUNT(*) INTO v FROM fact_compras_inventario WHERE compra_id = &qa_compra AND estado = 'ACTIVA' AND cantidad = 10;
  chk(v = 1, 'FACT_COMPRAS_INVENTARIO tiene la compra QA activa');
  SELECT COUNT(*) INTO v FROM fact_compras_inventario WHERE compra_id = &qa_compra_anulada AND estado = 'ANULADA';
  chk(v = 1, 'FACT_COMPRAS_INVENTARIO refleja la compra anulada');
  DBMS_OUTPUT.PUT_LINE('===== Flujo completo: Citus -> DWH (LNK_PG) =====');
  SELECT COUNT(*) INTO v FROM dim_cliente WHERE complejo_id = 1 AND cliente_id = &qa_cli AND nombre LIKE '%(editado)' AND rango_edad = '30-44';
  chk(v = 1, 'DIM_CLIENTE tiene el cliente QA con nombre editado y rango de edad 30-44');
  SELECT COUNT(*) INTO v FROM dim_membresia WHERE complejo_id = 1 AND cliente_id = &qa_cli AND nivel = 'Oro' AND estado = 'ACTIVA';
  chk(v = 1, 'DIM_MEMBRESIA tiene la membresia Oro activa');
  SELECT COUNT(*), SUM(precio), SUM(impuesto) INTO v, v2, v3 FROM fact_venta_taquilla
   WHERE complejo_id = 1 AND orden_id = &qa_orda AND estado = 'PAGADA' AND cliente_key <> 0 AND membresia_key <> 0
     AND pelicula_key = (SELECT pelicula_key FROM dim_pelicula WHERE pelicula_id = &qa_peli) AND sala_key IS NOT NULL;
  chk(v = 2 AND v2 = 200 AND v3 = 30, 'FACT_VENTA_TAQUILLA orden A: 2 boletos, precio 200, ISV 30, enlazados a pelicula, sala, cliente y membresia (' || v || '/' || v2 || '/' || v3 || ')');
  SELECT COUNT(*) INTO v FROM fact_venta_taquilla WHERE complejo_id = 1 AND orden_id = &qa_ordb AND estado = 'ANULADA';
  chk(v = 1, 'FACT_VENTA_TAQUILLA refleja la orden B anulada (incremental por fecha_modificacion)');
  SELECT COUNT(*) INTO v FROM fact_venta_taquilla WHERE complejo_id = 1 AND orden_id = &qa_ordc AND cliente_key = 0 AND membresia_key = 0;
  chk(v = 1, 'Venta sin cliente usa la fila 0 "Sin registro"');
  SELECT COUNT(*), SUM(subtotal) INTO v, v2 FROM fact_venta_dulceria WHERE complejo_id = 1 AND orden_id = &qa_ordd AND estado = 'PAGADA';
  chk(v = 2 AND v2 = 230, 'FACT_VENTA_DULCERIA orden D: 2 lineas, subtotal 230');
  SELECT COUNT(*) INTO v FROM fact_venta_dulceria WHERE complejo_id = 1 AND orden_id = &qa_orde AND estado = 'ANULADA';
  chk(v = 1, 'FACT_VENTA_DULCERIA refleja la orden E anulada');
  DBMS_OUTPUT.PUT_LINE('===== Flujo completo: MongoDB -> DWH (LNK_MONGO) =====');
  SELECT COUNT(*) INTO v FROM fact_experiencia_resenas r JOIN dim_pelicula p ON p.pelicula_key = r.pelicula_key
   WHERE r.resena_id = &qa_resena AND p.pelicula_id = &qa_peli AND r.calificacion = 4 AND r.num_tags = 3 AND r.cliente_key <> 0;
  chk(v = 1, 'FACT_EXPERIENCIA_RESENAS tiene la resena QA (calificacion 4, 3 tags) enlazada a la pelicula y al cliente');
  DBMS_OUTPUT.PUT_LINE('===== Calidad: bitacora, objetos y duplicados =====');
  SELECT COUNT(*) INTO v FROM etl_log WHERE estado = 'ERROR' AND inicio > SYSTIMESTAMP - INTERVAL '10' MINUTE;
  chk(v = 0, 'ETL_LOG sin errores en esta corrida');
  SELECT COUNT(*) INTO v FROM user_objects WHERE status <> 'VALID';
  chk(v = 0, 'Ningun objeto invalido en DWH_CINE');
  SELECT COUNT(*) - COUNT(DISTINCT complejo_id || '-' || boleto_id) INTO v FROM fact_venta_taquilla;
  chk(v = 0, 'Sin boletos duplicados en FACT_VENTA_TAQUILLA');
  SELECT COUNT(*) - COUNT(DISTINCT complejo_id || '-' || detalle_id) INTO v FROM fact_venta_dulceria;
  chk(v = 0, 'Sin lineas duplicadas en FACT_VENTA_DULCERIA');
  DBMS_OUTPUT.PUT_LINE('===== Conciliacion origen vs DWH =====');
  SELECT COUNT(*) INTO v FROM src_taquilla; SELECT COUNT(*) INTO v2 FROM fact_venta_taquilla;
  chk(v = v2, 'Boletos: origen Citus ' || v || ' = DWH ' || v2);
  SELECT COUNT(*) INTO v FROM src_dulceria; SELECT COUNT(*) INTO v2 FROM fact_venta_dulceria;
  chk(v = v2, 'Lineas de dulceria: origen ' || v || ' = DWH ' || v2);
  SELECT COUNT(*) INTO v FROM src_resenas; SELECT COUNT(*) INTO v2 FROM fact_experiencia_resenas;
  chk(v = v2, 'Resenas: origen Mongo ' || v || ' = DWH ' || v2);
  SELECT COUNT(*) INTO v FROM compras_inventario@lnk_oltp_oracle; SELECT COUNT(*) INTO v2 FROM fact_compras_inventario;
  chk(v = v2, 'Compras: origen Oracle ' || v || ' = DWH ' || v2);
  SELECT COUNT(*) INTO v FROM src_clientes; SELECT COUNT(*) - 1 INTO v2 FROM dim_cliente;
  chk(v = v2, 'Clientes: origen ' || v || ' = DIM_CLIENTE ' || v2 || ' (sin contar la fila 0)');
  SELECT ROUND(SUM(fn_num(precio)), 2) INTO v FROM src_taquilla WHERE estado = 'PAGADA';
  SELECT ROUND(SUM(precio), 2) INTO v2 FROM fact_venta_taquilla WHERE estado = 'PAGADA';
  chk(v = v2, 'Ingresos de taquilla pagados: origen ' || v || ' = DWH ' || v2);
  DBMS_OUTPUT.PUT_LINE('RESUMEN DWH (antes de idempotencia): OK=' || n_ok || ' FALLAS=' || n_ko);
END;
/
PROMPT ===== Idempotencia: segunda corrida de los hechos no debe cargar nada nuevo =====
EXEC sp_etl_hechos
COLUMN proceso FORMAT A35
SELECT proceso, estado, filas FROM etl_log WHERE log_id > (SELECT MAX(log_id) - 5 FROM etl_log) ORDER BY log_id;
PROMPT ===== Oracle Jobs: ejecucion manual de JOB_ETL_HECHOS =====
EXEC DBMS_SCHEDULER.RUN_JOB('JOB_ETL_HECHOS', use_current_session => TRUE)
COLUMN job_name FORMAT A22
COLUMN status FORMAT A12
SELECT job_name, enabled, state, run_count, failure_count, TO_CHAR(next_run_date, 'YYYY-MM-DD HH24:MI') proxima FROM user_scheduler_jobs;
SELECT job_name, status, TO_CHAR(actual_start_date, 'YYYY-MM-DD HH24:MI:SS') inicio FROM (SELECT * FROM user_scheduler_job_run_details ORDER BY log_id DESC) WHERE ROWNUM <= 4;
EXIT
