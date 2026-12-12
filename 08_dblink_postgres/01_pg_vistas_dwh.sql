-- Vistas de extraccion en Postgres/Citus (oltp_cine_taquilla) que el DWH Oracle consulta
-- por DB Link heterogeneo (LNK_PG -> gateway-pg / DG4ODBC). Todo sale como varchar para que
-- el gateway no tenga problemas de tipos (el ETL ya convierte con fn_num / fn_ts / fn_dt).
CREATE OR REPLACE VIEW v_dwh_clientes AS
SELECT cliente_id::varchar(30) AS cliente_id, complejo_id::varchar(30) AS complejo_id,
       nombre::varchar(200) AS nombre, email::varchar(200) AS email, genero::varchar(5) AS genero,
       to_char(fecha_nacimiento, 'YYYY-MM-DD')::varchar(30) AS fecha_nacimiento,
       to_char(fecha_registro AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_registro
FROM clientes;

CREATE OR REPLACE VIEW v_dwh_membresias AS
SELECT membresia_id::varchar(30) AS membresia_id, complejo_id::varchar(30) AS complejo_id,
       cliente_id::varchar(30) AS cliente_id, nivel::varchar(20) AS nivel,
       puntos_acumulados::varchar(30) AS puntos, to_char(fecha_inicio, 'YYYY-MM-DD')::varchar(30) AS fecha_inicio,
       estado::varchar(20) AS estado
FROM membresias_vip;

CREATE OR REPLACE VIEW v_dwh_taquilla AS
SELECT b.complejo_id::varchar(30) AS complejo_id, b.boleto_id::varchar(30) AS boleto_id,
       b.orden_taquilla_id::varchar(30) AS orden_id, b.funcion_id::varchar(30) AS funcion_id,
       b.tipo_entrada::varchar(20) AS tipo_entrada, b.precio_unitario::varchar(30) AS precio,
       b.activo::varchar(10) AS activo, o.cliente_id::varchar(30) AS cliente_id,
       o.canal_venta::varchar(20) AS canal, o.metodo_pago::varchar(20) AS metodo,
       to_char(o.fecha_compra AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_compra,
       o.estado::varchar(20) AS estado,
       to_char(o.fecha_modificacion AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_mod,
       round(b.precio_unitario * 0.15, 2)::varchar(30) AS impuesto
FROM detalle_boletos b
JOIN ordenes_taquilla o ON o.complejo_id = b.complejo_id AND o.orden_taquilla_id = b.orden_taquilla_id;

CREATE OR REPLACE VIEW v_dwh_dulceria AS
SELECT d.complejo_id::varchar(30) AS complejo_id, d.detalle_id::varchar(30) AS detalle_id,
       d.orden_dulceria_id::varchar(30) AS orden_id, d.producto_id::varchar(30) AS producto_id,
       d.cantidad::varchar(30) AS cantidad, d.precio_unitario::varchar(30) AS precio,
       d.subtotal::varchar(30) AS subtotal, o.cliente_id::varchar(30) AS cliente_id,
       o.canal_venta::varchar(20) AS canal, o.metodo_pago::varchar(20) AS metodo,
       to_char(o.fecha_compra AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_compra,
       o.estado::varchar(20) AS estado,
       to_char(o.fecha_modificacion AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_mod
FROM detalle_dulceria d
JOIN ordenes_dulceria o ON o.complejo_id = d.complejo_id AND o.orden_dulceria_id = d.orden_dulceria_id;

CREATE OR REPLACE VIEW v_dwh_ocupacion AS
SELECT funcion_id::varchar(30) AS funcion_id,
       (count(*) FILTER (WHERE activo))::varchar(30) AS vendidos,
       COALESCE(sum(precio_unitario) FILTER (WHERE activo), 0)::varchar(30) AS ingresos
FROM detalle_boletos
GROUP BY funcion_id;

SELECT 'clientes' AS vista, count(*) FROM v_dwh_clientes UNION ALL
SELECT 'membresias', count(*) FROM v_dwh_membresias UNION ALL
SELECT 'taquilla', count(*) FROM v_dwh_taquilla UNION ALL
SELECT 'dulceria', count(*) FROM v_dwh_dulceria UNION ALL
SELECT 'ocupacion', count(*) FROM v_dwh_ocupacion;
