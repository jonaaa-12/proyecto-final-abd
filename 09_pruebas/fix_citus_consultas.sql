-- Citus no puede planificar funciones LANGUAGE sql con parametros ("could not create distributed plan").
-- Se reescriben las 3 funciones de consulta en PL/pgSQL (RETURN QUERY), con la misma firma.
CREATE OR REPLACE FUNCTION sp_cliente_consultar(p_complejo int, p_texto text)
RETURNS TABLE (cliente_id bigint, nombre text, email text, nivel text, puntos int, estado text)
LANGUAGE plpgsql AS $$
#variable_conflict use_column
BEGIN
  RETURN QUERY
  SELECT c.cliente_id::bigint, c.nombre::text, c.email::text, m.nivel::text, m.puntos_acumulados::int, m.estado::text
    FROM clientes c LEFT JOIN membresias_vip m
      ON m.complejo_id = c.complejo_id AND m.cliente_id = c.cliente_id AND m.estado = 'ACTIVA'
   WHERE c.complejo_id = p_complejo AND (c.nombre ILIKE '%'||p_texto||'%' OR c.email ILIKE '%'||p_texto||'%')
   ORDER BY c.nombre LIMIT 100;
END $$;

CREATE OR REPLACE FUNCTION sp_orden_boletos_consultar(p_complejo int, p_orden bigint)
RETURNS TABLE (orden bigint, estado text, total numeric, fila char, asiento int, tipo text, precio numeric, activo boolean)
LANGUAGE plpgsql AS $$
#variable_conflict use_column
BEGIN
  RETURN QUERY
  SELECT o.orden_taquilla_id::bigint, o.estado::text, o.total::numeric, b.fila_asiento::char, b.numero_asiento::int,
         b.tipo_entrada::text, b.precio_unitario::numeric, b.activo
    FROM ordenes_taquilla o JOIN detalle_boletos b
      ON b.complejo_id = o.complejo_id AND b.orden_taquilla_id = o.orden_taquilla_id
   WHERE o.complejo_id = p_complejo AND o.orden_taquilla_id = p_orden;
END $$;

CREATE OR REPLACE FUNCTION sp_venta_dulceria_consultar(p_complejo int, p_desde date, p_hasta date)
RETURNS TABLE (orden bigint, fecha timestamptz, cliente bigint, total numeric, estado text)
LANGUAGE plpgsql AS $$
#variable_conflict use_column
BEGIN
  RETURN QUERY
  SELECT d.orden_dulceria_id::bigint, d.fecha_compra::timestamptz, d.cliente_id::bigint, d.total::numeric, d.estado::text
    FROM ordenes_dulceria d
   WHERE d.complejo_id = p_complejo AND d.fecha_compra::date BETWEEN p_desde AND p_hasta ORDER BY d.fecha_compra;
END $$;

\echo ===== Prueba de las 3 consultas =====
BEGIN;
SELECT sp_cliente_insertar(1, 'Cliente Prueba', 'prueba.tester@demo.hn', 'M', DATE '2000-01-01') AS nuevo_id;
SELECT * FROM sp_cliente_consultar(1, 'prueba.tester');
ROLLBACK;
SELECT count(*) AS boletos_orden_1 FROM sp_orden_boletos_consultar(1, 1);
SELECT count(*) AS ordenes_dulceria_2026 FROM sp_venta_dulceria_consultar(1, DATE '2026-01-01', DATE '2026-12-31');
