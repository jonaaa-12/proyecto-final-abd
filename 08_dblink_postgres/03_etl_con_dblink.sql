SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
-- 15 ETL del DWH_CINE (esquema dwh_cine). Sin lineas en blanco dentro de los bloques (DBeaver).
ALTER SESSION SET CURRENT_SCHEMA = dwh_cine;
CREATE OR REPLACE FUNCTION fn_num(p VARCHAR2) RETURN NUMBER DETERMINISTIC AS
BEGIN RETURN TO_NUMBER(p, '999999999999.9999', 'NLS_NUMERIC_CHARACTERS=''.,'''); EXCEPTION WHEN OTHERS THEN RETURN NULL; END;
/
CREATE OR REPLACE FUNCTION fn_ts(p VARCHAR2) RETURN TIMESTAMP DETERMINISTIC AS
BEGIN RETURN TO_TIMESTAMP(SUBSTR(p,1,19), 'YYYY-MM-DD HH24:MI:SS'); EXCEPTION WHEN OTHERS THEN RETURN NULL; END;
/
CREATE OR REPLACE FUNCTION fn_dt(p VARCHAR2) RETURN DATE DETERMINISTIC AS
BEGIN RETURN TO_DATE(SUBSTR(p,1,10), 'YYYY-MM-DD'); EXCEPTION WHEN OTHERS THEN RETURN NULL; END;
/
CREATE OR REPLACE FUNCTION fn_log_ini(p_proceso VARCHAR2) RETURN NUMBER AS PRAGMA AUTONOMOUS_TRANSACTION; v NUMBER;
BEGIN INSERT INTO etl_log (proceso, inicio, estado) VALUES (p_proceso, SYSTIMESTAMP, 'EJECUTANDO') RETURNING log_id INTO v; COMMIT; RETURN v; END;
/
CREATE OR REPLACE PROCEDURE sp_log_fin(p_id NUMBER, p_filas NUMBER, p_estado VARCHAR2, p_msg VARCHAR2 DEFAULT NULL) AS PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN UPDATE etl_log SET fin = SYSTIMESTAMP, filas = p_filas, estado = p_estado, mensaje = SUBSTR(p_msg,1,1000) WHERE log_id = p_id; COMMIT; END;
/
CREATE OR REPLACE FUNCTION fn_wm(p_proceso VARCHAR2) RETURN TIMESTAMP AS v TIMESTAMP;
BEGIN SELECT ultimo_valor INTO v FROM etl_watermark WHERE proceso = p_proceso; RETURN v;
EXCEPTION WHEN NO_DATA_FOUND THEN RETURN TIMESTAMP '1900-01-01 00:00:00'; END;
/
CREATE OR REPLACE PROCEDURE sp_set_wm(p_proceso VARCHAR2, p_valor TIMESTAMP) AS
BEGIN
  IF p_valor IS NULL THEN RETURN; END IF;
  MERGE INTO etl_watermark w USING (SELECT p_proceso p, p_valor v FROM dual) s ON (w.proceso = s.p)
  WHEN MATCHED THEN UPDATE SET w.ultimo_valor = GREATEST(w.ultimo_valor, s.v), w.actualizado = SYSTIMESTAMP
  WHEN NOT MATCHED THEN INSERT (proceso, ultimo_valor) VALUES (s.p, s.v);
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_complejo AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_COMPLEJO');
  MERGE INTO dim_complejo d USING (SELECT complejo_id, nombre, ciudad, region, fecha_apertura, activo FROM complejos@lnk_oltp_oracle) s ON (d.complejo_id = s.complejo_id)
  WHEN MATCHED THEN UPDATE SET d.nombre = s.nombre, d.ciudad = s.ciudad, d.region = s.region, d.fecha_apertura = s.fecha_apertura, d.activo = s.activo
  WHEN NOT MATCHED THEN INSERT (complejo_id, nombre, ciudad, region, fecha_apertura, activo) VALUES (s.complejo_id, s.nombre, s.ciudad, s.region, s.fecha_apertura, s.activo);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_sala AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_SALA');
  MERGE INTO dim_sala d USING (SELECT sala_id, complejo_id, numero_sala, tipo_sala, capacidad FROM salas@lnk_oltp_oracle) s ON (d.sala_id = s.sala_id)
  WHEN MATCHED THEN UPDATE SET d.complejo_id = s.complejo_id, d.numero_sala = s.numero_sala, d.tipo_sala = s.tipo_sala, d.capacidad = s.capacidad
  WHEN NOT MATCHED THEN INSERT (sala_id, complejo_id, numero_sala, tipo_sala, capacidad) VALUES (s.sala_id, s.complejo_id, s.numero_sala, s.tipo_sala, s.capacidad);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_distribuidora AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_DISTRIBUIDORA');
  MERGE INTO dim_distribuidora d USING (SELECT distribuidora_id, nombre, pais, porcentaje_regalia FROM distribuidoras@lnk_oltp_oracle) s ON (d.distribuidora_id = s.distribuidora_id)
  WHEN MATCHED THEN UPDATE SET d.nombre = s.nombre, d.pais = s.pais, d.porcentaje_regalia = s.porcentaje_regalia
  WHEN NOT MATCHED THEN INSERT (distribuidora_id, nombre, pais, porcentaje_regalia) VALUES (s.distribuidora_id, s.nombre, s.pais, s.porcentaje_regalia);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_pelicula AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_PELICULA');
  MERGE INTO dim_pelicula d USING (SELECT pelicula_id, distribuidora_id, titulo, genero, clasificacion, duracion_min, fecha_estreno FROM peliculas@lnk_oltp_oracle) s ON (d.pelicula_id = s.pelicula_id)
  WHEN MATCHED THEN UPDATE SET d.distribuidora_id = s.distribuidora_id, d.titulo = s.titulo, d.genero = s.genero, d.clasificacion = s.clasificacion, d.duracion_min = s.duracion_min, d.fecha_estreno = s.fecha_estreno
  WHEN NOT MATCHED THEN INSERT (pelicula_id, distribuidora_id, titulo, genero, clasificacion, duracion_min, fecha_estreno) VALUES (s.pelicula_id, s.distribuidora_id, s.titulo, s.genero, s.clasificacion, s.duracion_min, s.fecha_estreno);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_empleado AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_EMPLEADO');
  MERGE INTO dim_empleado d USING (SELECT empleado_id, complejo_id, nombre, puesto, fecha_ingreso FROM empleados@lnk_oltp_oracle) s ON (d.empleado_id = s.empleado_id)
  WHEN MATCHED THEN UPDATE SET d.complejo_id = s.complejo_id, d.nombre = s.nombre, d.puesto = s.puesto, d.fecha_ingreso = s.fecha_ingreso
  WHEN NOT MATCHED THEN INSERT (empleado_id, complejo_id, nombre, puesto, fecha_ingreso) VALUES (s.empleado_id, s.complejo_id, s.nombre, s.puesto, s.fecha_ingreso);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_proveedor AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_PROVEEDOR');
  MERGE INTO dim_proveedor d USING (SELECT proveedor_id, nombre, contacto, categoria FROM proveedores@lnk_oltp_oracle) s ON (d.proveedor_id = s.proveedor_id)
  WHEN MATCHED THEN UPDATE SET d.nombre = s.nombre, d.contacto = s.contacto, d.categoria = s.categoria
  WHEN NOT MATCHED THEN INSERT (proveedor_id, nombre, contacto, categoria) VALUES (s.proveedor_id, s.nombre, s.contacto, s.categoria);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_producto_dulceria AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_PRODUCTO_DULCERIA');
  MERGE INTO dim_producto_dulceria d USING (SELECT producto_id, proveedor_id, nombre, categoria, costo_unitario, precio_venta FROM productos_dulceria@lnk_oltp_oracle) s ON (d.producto_id = s.producto_id)
  WHEN MATCHED THEN UPDATE SET d.proveedor_id = s.proveedor_id, d.nombre = s.nombre, d.categoria = s.categoria, d.costo_unitario = s.costo_unitario, d.precio_venta = s.precio_venta
  WHEN NOT MATCHED THEN INSERT (producto_id, proveedor_id, nombre, categoria, costo_unitario, precio_venta) VALUES (s.producto_id, s.proveedor_id, s.nombre, s.categoria, s.costo_unitario, s.precio_venta);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_promocion AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_PROMOCION');
  MERGE INTO dim_promocion d USING (SELECT fn_num(cupon_id) cupon_id, codigo, tipo tipo_descuento, fn_num(valor) valor_descuento, aplica_a, fn_dt(fecha_inicio) fecha_inicio, fn_dt(fecha_fin) fecha_fin, fn_num(activo) activo FROM ext_promociones) s ON (d.cupon_id = s.cupon_id)
  WHEN MATCHED THEN UPDATE SET d.codigo = s.codigo, d.tipo_descuento = s.tipo_descuento, d.valor_descuento = s.valor_descuento, d.aplica_a = s.aplica_a, d.fecha_inicio = s.fecha_inicio, d.fecha_fin = s.fecha_fin, d.activo = s.activo
  WHEN NOT MATCHED THEN INSERT (cupon_id, codigo, tipo_descuento, valor_descuento, aplica_a, fecha_inicio, fecha_fin, activo) VALUES (s.cupon_id, s.codigo, s.tipo_descuento, s.valor_descuento, s.aplica_a, s.fecha_inicio, s.fecha_fin, s.activo);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_cliente AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_CLIENTE');
  MERGE INTO dim_cliente d USING (SELECT fn_num(complejo_id) complejo_id, fn_num(cliente_id) cliente_id, nombre, email, genero, fn_dt(fecha_nacimiento) fecha_nacimiento, fn_dt(fecha_registro) fecha_registro, CASE WHEN fn_dt(fecha_nacimiento) IS NULL THEN 'N/A' WHEN MONTHS_BETWEEN(SYSDATE, fn_dt(fecha_nacimiento))/12 < 18 THEN '<18' WHEN MONTHS_BETWEEN(SYSDATE, fn_dt(fecha_nacimiento))/12 < 30 THEN '18-29' WHEN MONTHS_BETWEEN(SYSDATE, fn_dt(fecha_nacimiento))/12 < 45 THEN '30-44' WHEN MONTHS_BETWEEN(SYSDATE, fn_dt(fecha_nacimiento))/12 < 60 THEN '45-59' ELSE '60+' END rango_edad FROM src_clientes) s ON (d.complejo_id = s.complejo_id AND d.cliente_id = s.cliente_id)
  WHEN MATCHED THEN UPDATE SET d.nombre = s.nombre, d.email = s.email, d.genero = s.genero, d.fecha_nacimiento = s.fecha_nacimiento, d.rango_edad = s.rango_edad, d.fecha_registro = s.fecha_registro
  WHEN NOT MATCHED THEN INSERT (complejo_id, cliente_id, nombre, email, genero, fecha_nacimiento, rango_edad, fecha_registro) VALUES (s.complejo_id, s.cliente_id, s.nombre, s.email, s.genero, s.fecha_nacimiento, s.rango_edad, s.fecha_registro);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dim_membresia AS v_log NUMBER; v_n NUMBER;
BEGIN
  v_log := fn_log_ini('SP_ETL_DIM_MEMBRESIA');
  MERGE INTO dim_membresia d USING (SELECT fn_num(complejo_id) complejo_id, fn_num(membresia_id) membresia_id, fn_num(cliente_id) cliente_id, nivel, fn_num(puntos) puntos_acumulados, fn_dt(fecha_inicio) fecha_inicio, estado FROM src_membresias) s ON (d.complejo_id = s.complejo_id AND d.membresia_id = s.membresia_id)
  WHEN MATCHED THEN UPDATE SET d.cliente_id = s.cliente_id, d.nivel = s.nivel, d.puntos_acumulados = s.puntos_acumulados, d.fecha_inicio = s.fecha_inicio, d.estado = s.estado
  WHEN NOT MATCHED THEN INSERT (complejo_id, membresia_id, cliente_id, nivel, puntos_acumulados, fecha_inicio, estado) VALUES (s.complejo_id, s.membresia_id, s.cliente_id, s.nivel, s.puntos_acumulados, s.fecha_inicio, s.estado);
  v_n := SQL%ROWCOUNT; COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_fact_venta_taquilla AS v_log NUMBER; v_n NUMBER; v_wm TIMESTAMP; v_nuevo TIMESTAMP;
BEGIN
  v_log := fn_log_ini('SP_ETL_FACT_VENTA_TAQUILLA');
  v_wm := fn_wm('SP_ETL_FACT_VENTA_TAQUILLA');
  SELECT NVL(MAX(fn_ts(fecha_mod)), v_wm) INTO v_nuevo FROM src_taquilla;
  MERGE INTO fact_venta_taquilla d USING (SELECT fn_num(t.complejo_id) complejo_id, fn_num(t.boleto_id) boleto_id, fn_num(t.orden_id) orden_id, fn_num(t.funcion_id) funcion_id, TO_NUMBER(TO_CHAR(fn_dt(t.fecha_compra),'YYYYMMDD')) tiempo_key, dc.complejo_key, ds.sala_key, dp.pelicula_key, NVL(dcl.cliente_key,0) cliente_key, NVL(dm.membresia_key,0) membresia_key, t.canal canal_venta, t.metodo metodo_pago, t.tipo_entrada, fn_num(t.precio) precio, fn_num(t.impuesto) impuesto, fn_num(t.precio) + fn_num(t.impuesto) total, t.estado FROM src_taquilla t JOIN dim_complejo dc ON dc.complejo_id = fn_num(t.complejo_id) LEFT JOIN funciones@lnk_oltp_oracle f ON f.funcion_id = fn_num(t.funcion_id) LEFT JOIN dim_sala ds ON ds.sala_id = f.sala_id LEFT JOIN dim_pelicula dp ON dp.pelicula_id = f.pelicula_id LEFT JOIN dim_cliente dcl ON dcl.complejo_id = fn_num(t.complejo_id) AND dcl.cliente_id = fn_num(t.cliente_id) LEFT JOIN dim_membresia dm ON dm.complejo_id = fn_num(t.complejo_id) AND dm.cliente_id = fn_num(t.cliente_id) AND dm.estado = 'ACTIVA' WHERE fn_ts(t.fecha_mod) > v_wm) s ON (d.complejo_id = s.complejo_id AND d.boleto_id = s.boleto_id)
  WHEN MATCHED THEN UPDATE SET d.precio = s.precio, d.impuesto = s.impuesto, d.total = s.total, d.estado = s.estado, d.cliente_key = s.cliente_key, d.membresia_key = s.membresia_key
  WHEN NOT MATCHED THEN INSERT (complejo_id, boleto_id, orden_id, funcion_id, tiempo_key, complejo_key, sala_key, pelicula_key, cliente_key, membresia_key, canal_venta, metodo_pago, tipo_entrada, precio, impuesto, total, estado) VALUES (s.complejo_id, s.boleto_id, s.orden_id, s.funcion_id, s.tiempo_key, s.complejo_key, s.sala_key, s.pelicula_key, s.cliente_key, s.membresia_key, s.canal_venta, s.metodo_pago, s.tipo_entrada, s.precio, s.impuesto, s.total, s.estado);
  v_n := SQL%ROWCOUNT; sp_set_wm('SP_ETL_FACT_VENTA_TAQUILLA', v_nuevo); COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_fact_venta_dulceria AS v_log NUMBER; v_n NUMBER; v_wm TIMESTAMP; v_nuevo TIMESTAMP;
BEGIN
  v_log := fn_log_ini('SP_ETL_FACT_VENTA_DULCERIA');
  v_wm := fn_wm('SP_ETL_FACT_VENTA_DULCERIA');
  SELECT NVL(MAX(fn_ts(fecha_mod)), v_wm) INTO v_nuevo FROM src_dulceria;
  MERGE INTO fact_venta_dulceria d USING (SELECT fn_num(t.complejo_id) complejo_id, fn_num(t.detalle_id) detalle_id, fn_num(t.orden_id) orden_id, TO_NUMBER(TO_CHAR(fn_dt(t.fecha_compra),'YYYYMMDD')) tiempo_key, dc.complejo_key, dpr.producto_key, NVL(dcl.cliente_key,0) cliente_key, NVL(dm.membresia_key,0) membresia_key, t.canal canal_venta, t.metodo metodo_pago, fn_num(t.cantidad) cantidad, fn_num(t.precio) precio_unitario, fn_num(t.subtotal) subtotal, t.estado FROM src_dulceria t JOIN dim_complejo dc ON dc.complejo_id = fn_num(t.complejo_id) JOIN dim_producto_dulceria dpr ON dpr.producto_id = fn_num(t.producto_id) LEFT JOIN dim_cliente dcl ON dcl.complejo_id = fn_num(t.complejo_id) AND dcl.cliente_id = fn_num(t.cliente_id) LEFT JOIN dim_membresia dm ON dm.complejo_id = fn_num(t.complejo_id) AND dm.cliente_id = fn_num(t.cliente_id) AND dm.estado = 'ACTIVA' WHERE fn_ts(t.fecha_mod) > v_wm) s ON (d.complejo_id = s.complejo_id AND d.detalle_id = s.detalle_id)
  WHEN MATCHED THEN UPDATE SET d.cantidad = s.cantidad, d.precio_unitario = s.precio_unitario, d.subtotal = s.subtotal, d.estado = s.estado, d.cliente_key = s.cliente_key, d.membresia_key = s.membresia_key
  WHEN NOT MATCHED THEN INSERT (complejo_id, detalle_id, orden_id, tiempo_key, complejo_key, producto_key, cliente_key, membresia_key, canal_venta, metodo_pago, cantidad, precio_unitario, subtotal, estado) VALUES (s.complejo_id, s.detalle_id, s.orden_id, s.tiempo_key, s.complejo_key, s.producto_key, s.cliente_key, s.membresia_key, s.canal_venta, s.metodo_pago, s.cantidad, s.precio_unitario, s.subtotal, s.estado);
  v_n := SQL%ROWCOUNT; sp_set_wm('SP_ETL_FACT_VENTA_DULCERIA', v_nuevo); COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_fact_ocupacion_funcion AS v_log NUMBER; v_n NUMBER; v_wm TIMESTAMP; v_nuevo TIMESTAMP;
BEGIN
  v_log := fn_log_ini('SP_ETL_FACT_OCUPACION_FUNCION');
  v_wm := fn_wm('SP_ETL_FACT_OCUPACION_FUNCION');
  SELECT CAST(LEAST(NVL((SELECT MAX(fecha_hora_inicio) FROM funciones@lnk_oltp_oracle WHERE fecha_hora_inicio <= SYSDATE + 1), SYSDATE), SYSDATE) AS TIMESTAMP) INTO v_nuevo FROM dual;
  MERGE INTO fact_ocupacion_funcion d USING (SELECT f.funcion_id, TO_NUMBER(TO_CHAR(f.fecha_hora_inicio,'YYYYMMDD')) tiempo_key, dc.complejo_key, ds.sala_key, dp.pelicula_key, TO_NUMBER(TO_CHAR(f.fecha_hora_inicio,'HH24')) hora_inicio, ds.capacidad, NVL(fn_num(o.vendidos),0) boletos_vendidos, ROUND(NVL(fn_num(o.vendidos),0) * 100 / ds.capacidad, 2) ocupacion_pct, NVL(fn_num(o.ingresos),0) ingresos, f.estado FROM funciones@lnk_oltp_oracle f JOIN dim_complejo dc ON dc.complejo_id = f.complejo_id JOIN dim_sala ds ON ds.sala_id = f.sala_id JOIN dim_pelicula dp ON dp.pelicula_id = f.pelicula_id LEFT JOIN src_ocupacion o ON fn_num(o.funcion_id) = f.funcion_id WHERE f.fecha_hora_inicio > CAST(v_wm AS DATE) - 2 AND f.fecha_hora_inicio <= SYSDATE + 1) s ON (d.funcion_id = s.funcion_id)
  WHEN MATCHED THEN UPDATE SET d.boletos_vendidos = s.boletos_vendidos, d.ocupacion_pct = s.ocupacion_pct, d.ingresos = s.ingresos, d.estado = s.estado
  WHEN NOT MATCHED THEN INSERT (funcion_id, tiempo_key, complejo_key, sala_key, pelicula_key, hora_inicio, capacidad, boletos_vendidos, ocupacion_pct, ingresos, estado) VALUES (s.funcion_id, s.tiempo_key, s.complejo_key, s.sala_key, s.pelicula_key, s.hora_inicio, s.capacidad, s.boletos_vendidos, s.ocupacion_pct, s.ingresos, s.estado);
  v_n := SQL%ROWCOUNT; sp_set_wm('SP_ETL_FACT_OCUPACION_FUNCION', v_nuevo); COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_fact_compras_inventario AS v_log NUMBER; v_n NUMBER; v_wm TIMESTAMP; v_nuevo TIMESTAMP;
BEGIN
  v_log := fn_log_ini('SP_ETL_FACT_COMPRAS_INVENTARIO');
  v_wm := fn_wm('SP_ETL_FACT_COMPRAS_INVENTARIO');
  SELECT CAST(NVL((SELECT MAX(fecha_compra) FROM compras_inventario@lnk_oltp_oracle), v_wm) AS TIMESTAMP) INTO v_nuevo FROM dual;
  MERGE INTO fact_compras_inventario d USING (SELECT c.compra_id, TO_NUMBER(TO_CHAR(c.fecha_compra,'YYYYMMDD')) tiempo_key, dc.complejo_key, dpv.proveedor_key, dpr.producto_key, de.empleado_key, c.cantidad, c.costo_total, ROUND(c.costo_total / c.cantidad, 4) costo_unitario, c.estado FROM compras_inventario@lnk_oltp_oracle c JOIN dim_complejo dc ON dc.complejo_id = c.complejo_id JOIN dim_proveedor dpv ON dpv.proveedor_id = c.proveedor_id JOIN dim_producto_dulceria dpr ON dpr.producto_id = c.producto_id JOIN dim_empleado de ON de.empleado_id = c.empleado_id WHERE c.fecha_compra >= CAST(v_wm AS DATE) - 7) s ON (d.compra_id = s.compra_id)
  WHEN MATCHED THEN UPDATE SET d.cantidad = s.cantidad, d.costo_total = s.costo_total, d.costo_unitario = s.costo_unitario, d.estado = s.estado
  WHEN NOT MATCHED THEN INSERT (compra_id, tiempo_key, complejo_key, proveedor_key, producto_key, empleado_key, cantidad, costo_total, costo_unitario, estado) VALUES (s.compra_id, s.tiempo_key, s.complejo_key, s.proveedor_key, s.producto_key, s.empleado_key, s.cantidad, s.costo_total, s.costo_unitario, s.estado);
  v_n := SQL%ROWCOUNT; sp_set_wm('SP_ETL_FACT_COMPRAS_INVENTARIO', v_nuevo); COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_fact_experiencia_resenas AS v_log NUMBER; v_n NUMBER; v_wm TIMESTAMP; v_nuevo TIMESTAMP;
BEGIN
  v_log := fn_log_ini('SP_ETL_FACT_EXPERIENCIA_RESENAS');
  v_wm := fn_wm('SP_ETL_FACT_EXPERIENCIA_RESENAS');
  SELECT NVL(MAX(fn_ts(fecha)), v_wm) INTO v_nuevo FROM ext_resenas;
  MERGE INTO fact_experiencia_resenas d USING (SELECT fn_num(r.resena_id) resena_id, TO_NUMBER(TO_CHAR(fn_dt(r.fecha),'YYYYMMDD')) tiempo_key, dc.complejo_key, dp.pelicula_key, NVL(dcl.cliente_key,0) cliente_key, fn_num(r.calificacion) calificacion, fn_num(r.num_tags) num_tags, fn_num(r.longitud) longitud_comentario FROM ext_resenas r JOIN dim_complejo dc ON dc.complejo_id = fn_num(r.complejo_id) JOIN dim_pelicula dp ON dp.pelicula_id = fn_num(r.pelicula_id) LEFT JOIN dim_cliente dcl ON dcl.complejo_id = fn_num(r.complejo_id) AND dcl.cliente_id = fn_num(r.cliente_id) WHERE fn_ts(r.fecha) > v_wm) s ON (d.resena_id = s.resena_id)
  WHEN MATCHED THEN UPDATE SET d.calificacion = s.calificacion, d.num_tags = s.num_tags, d.longitud_comentario = s.longitud_comentario
  WHEN NOT MATCHED THEN INSERT (resena_id, tiempo_key, complejo_key, pelicula_key, cliente_key, calificacion, num_tags, longitud_comentario) VALUES (s.resena_id, s.tiempo_key, s.complejo_key, s.pelicula_key, s.cliente_key, s.calificacion, s.num_tags, s.longitud_comentario);
  v_n := SQL%ROWCOUNT; sp_set_wm('SP_ETL_FACT_EXPERIENCIA_RESENAS', v_nuevo); COMMIT; sp_log_fin(v_log, v_n, 'EXITO');
EXCEPTION WHEN OTHERS THEN ROLLBACK; sp_log_fin(v_log, 0, 'ERROR', SQLERRM); RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_dimensiones AS
BEGIN
  FOR p IN (SELECT column_value n FROM TABLE(sys.odcivarchar2list('SP_ETL_DIM_COMPLEJO','SP_ETL_DIM_SALA','SP_ETL_DIM_DISTRIBUIDORA','SP_ETL_DIM_PELICULA','SP_ETL_DIM_EMPLEADO','SP_ETL_DIM_PROVEEDOR','SP_ETL_DIM_PRODUCTO_DULCERIA','SP_ETL_DIM_CLIENTE','SP_ETL_DIM_MEMBRESIA','SP_ETL_DIM_PROMOCION'))) LOOP
    BEGIN EXECUTE IMMEDIATE 'BEGIN ' || p.n || '; END;'; EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
END;
/
CREATE OR REPLACE PROCEDURE sp_etl_hechos AS
BEGIN
  FOR p IN (SELECT column_value n FROM TABLE(sys.odcivarchar2list('SP_ETL_FACT_VENTA_TAQUILLA','SP_ETL_FACT_VENTA_DULCERIA','SP_ETL_FACT_OCUPACION_FUNCION','SP_ETL_FACT_COMPRAS_INVENTARIO','SP_ETL_FACT_EXPERIENCIA_RESENAS'))) LOOP
    BEGIN EXECUTE IMMEDIATE 'BEGIN ' || p.n || '; END;'; EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
END;
/
SELECT object_name, status FROM all_objects WHERE owner='DWH_CINE' AND status<>'VALID';
EXIT
