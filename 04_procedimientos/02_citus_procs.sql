-- Formularios 3, 4 y 5 (Postgres + Citus, base oltp_cine_taquilla). Ejecutar en el coordinador.

-- ===== FORMULARIO 3: Clientes y membresias VIP =====
CREATE OR REPLACE FUNCTION sp_cliente_insertar(p_complejo int, p_nombre text, p_email text,
  p_genero char, p_nacimiento date) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_id bigint;
BEGIN
  v_id := nextval('seq_cliente');
  INSERT INTO clientes (cliente_id, complejo_id, nombre, email, genero, fecha_nacimiento)
  VALUES (v_id, p_complejo, p_nombre, p_email, p_genero, p_nacimiento);
  RETURN v_id;
EXCEPTION WHEN unique_violation OR internal_error THEN
  IF SQLERRM NOT LIKE '%duplicate key%' THEN RAISE; END IF;
  RAISE EXCEPTION 'Ya existe un cliente con el correo % en el complejo %', p_email, p_complejo;
END $$;

CREATE OR REPLACE PROCEDURE sp_cliente_actualizar(p_complejo int, p_cliente bigint, p_nombre text, p_email text)
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE clientes SET nombre = p_nombre, email = p_email
   WHERE complejo_id = p_complejo AND cliente_id = p_cliente;
  IF NOT FOUND THEN RAISE EXCEPTION 'Cliente % no existe', p_cliente; END IF;
EXCEPTION WHEN unique_violation OR internal_error THEN
  IF SQLERRM NOT LIKE '%duplicate key%' THEN RAISE; END IF;
  RAISE EXCEPTION 'El correo % ya esta en uso', p_email;
END $$;

CREATE OR REPLACE FUNCTION sp_membresia_afiliar(p_complejo int, p_cliente bigint, p_nivel text)
RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_id bigint;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM clientes WHERE complejo_id = p_complejo AND cliente_id = p_cliente) THEN
    RAISE EXCEPTION 'Cliente % no existe en el complejo %', p_cliente, p_complejo;
  END IF;
  IF EXISTS (SELECT 1 FROM membresias_vip WHERE complejo_id = p_complejo AND cliente_id = p_cliente AND estado = 'ACTIVA') THEN
    RAISE EXCEPTION 'El cliente ya tiene una membresia activa';
  END IF;
  v_id := nextval('seq_membresia');
  INSERT INTO membresias_vip (membresia_id, complejo_id, cliente_id, nivel, puntos_acumulados, fecha_inicio, estado)
  VALUES (v_id, p_complejo, p_cliente, p_nivel, 0, current_date, 'ACTIVA');
  RETURN v_id;
END $$;

CREATE OR REPLACE PROCEDURE sp_membresia_cambiar_estado(p_complejo int, p_membresia bigint, p_estado text)
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE membresias_vip SET estado = p_estado WHERE complejo_id = p_complejo AND membresia_id = p_membresia;
  IF NOT FOUND THEN RAISE EXCEPTION 'Membresia % no existe', p_membresia; END IF;
END $$;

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

-- ===== FORMULARIO 4: Venta de boletos (encabezado + detalle + totales + puntos) =====
-- p_boletos: [{"fila":"A","numero":5,"tipo":"Adulto","precio":90}, ...]
CREATE OR REPLACE FUNCTION sp_venta_boletos(p_complejo int, p_cliente bigint, p_funcion bigint,
  p_canal text, p_metodo text, p_boletos jsonb) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_orden bigint; v_n int; v_sub numeric(12,2); v_imp numeric(12,2); v_tot numeric(12,2); v_ppl numeric;
BEGIN
  v_n := jsonb_array_length(p_boletos);
  IF v_n IS NULL OR v_n = 0 THEN RAISE EXCEPTION 'La venta debe incluir al menos un boleto'; END IF;
  SELECT COALESCE(sum((b->>'precio')::numeric), 0) INTO v_sub FROM jsonb_array_elements(p_boletos) b;
  v_imp := round(v_sub * 0.15, 2);
  v_tot := v_sub + v_imp;
  v_orden := nextval('seq_orden_taq');
  INSERT INTO ordenes_taquilla (orden_taquilla_id, complejo_id, cliente_id, funcion_id, canal_venta, metodo_pago,
                                fecha_compra, total_boletos, subtotal, impuestos, total, estado, fecha_modificacion)
  VALUES (v_orden, p_complejo, p_cliente, p_funcion, p_canal, p_metodo, now(), v_n, v_sub, v_imp, v_tot, 'PAGADA', now());
  INSERT INTO detalle_boletos (boleto_id, complejo_id, orden_taquilla_id, funcion_id, fila_asiento, numero_asiento,
                               tipo_entrada, precio_unitario, activo)
  SELECT nextval('seq_boleto'), p_complejo, v_orden, p_funcion, b->>'fila', (b->>'numero')::int,
         b->>'tipo', (b->>'precio')::numeric, true
    FROM jsonb_array_elements(p_boletos) b;
  IF p_cliente IS NOT NULL THEN       -- puntos para la membresia activa
    SELECT n.puntos_por_lempira INTO v_ppl FROM membresias_vip m JOIN cat_nivel_vip n ON n.nivel = m.nivel
     WHERE m.complejo_id = p_complejo AND m.cliente_id = p_cliente AND m.estado = 'ACTIVA';
    IF v_ppl IS NOT NULL THEN
      UPDATE membresias_vip SET puntos_acumulados = puntos_acumulados + floor(v_tot * v_ppl)::int
       WHERE complejo_id = p_complejo AND cliente_id = p_cliente AND estado = 'ACTIVA';
    END IF;
  END IF;
  RETURN v_orden;
EXCEPTION WHEN unique_violation OR internal_error THEN
  IF SQLERRM NOT LIKE '%duplicate key%' THEN RAISE; END IF;
  RAISE EXCEPTION 'Uno de los asientos ya fue vendido para la funcion %', p_funcion;
END $$;

CREATE OR REPLACE PROCEDURE sp_anular_venta_boletos(p_complejo int, p_orden bigint)
LANGUAGE plpgsql AS $$
DECLARE v_tot numeric; v_cli bigint; v_ppl numeric;
BEGIN
  SELECT total, cliente_id INTO v_tot, v_cli FROM ordenes_taquilla
   WHERE complejo_id = p_complejo AND orden_taquilla_id = p_orden AND estado = 'PAGADA' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Orden inexistente o ya anulada'; END IF;
  UPDATE ordenes_taquilla SET estado = 'ANULADA', fecha_modificacion = now()
   WHERE complejo_id = p_complejo AND orden_taquilla_id = p_orden;
  UPDATE detalle_boletos SET activo = false WHERE complejo_id = p_complejo AND orden_taquilla_id = p_orden;
  IF v_cli IS NOT NULL THEN
    SELECT n.puntos_por_lempira INTO v_ppl FROM membresias_vip m JOIN cat_nivel_vip n ON n.nivel = m.nivel
     WHERE m.complejo_id = p_complejo AND m.cliente_id = v_cli AND m.estado = 'ACTIVA';
    IF v_ppl IS NOT NULL THEN
      UPDATE membresias_vip SET puntos_acumulados = greatest(0, puntos_acumulados - floor(v_tot * v_ppl)::int)
       WHERE complejo_id = p_complejo AND cliente_id = v_cli AND estado = 'ACTIVA';
    END IF;
  END IF;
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

-- ===== FORMULARIO 5: Venta de dulceria =====
-- p_items: [{"producto_id":1,"cantidad":2,"precio":25.00}, ...]
CREATE OR REPLACE FUNCTION sp_venta_dulceria(p_complejo int, p_cliente bigint, p_canal text, p_metodo text, p_items jsonb)
RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v_orden bigint; v_tot numeric(12,2); v_ppl numeric;
BEGIN
  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN RAISE EXCEPTION 'La venta debe incluir al menos un producto'; END IF;
  SELECT sum((i->>'cantidad')::int * (i->>'precio')::numeric) INTO v_tot FROM jsonb_array_elements(p_items) i;
  v_orden := nextval('seq_orden_dul');
  INSERT INTO ordenes_dulceria (orden_dulceria_id, complejo_id, cliente_id, fecha_compra, canal_venta, metodo_pago,
                                total, estado, fecha_modificacion)
  VALUES (v_orden, p_complejo, p_cliente, now(), p_canal, p_metodo, v_tot, 'PAGADA', now());
  INSERT INTO detalle_dulceria (detalle_id, complejo_id, orden_dulceria_id, producto_id, cantidad, precio_unitario, subtotal)
  SELECT nextval('seq_detalle_dul'), p_complejo, v_orden, (i->>'producto_id')::int, (i->>'cantidad')::int,
         (i->>'precio')::numeric, (i->>'cantidad')::int * (i->>'precio')::numeric
    FROM jsonb_array_elements(p_items) i;
  IF p_cliente IS NOT NULL THEN
    SELECT n.puntos_por_lempira INTO v_ppl FROM membresias_vip m JOIN cat_nivel_vip n ON n.nivel = m.nivel
     WHERE m.complejo_id = p_complejo AND m.cliente_id = p_cliente AND m.estado = 'ACTIVA';
    IF v_ppl IS NOT NULL THEN
      UPDATE membresias_vip SET puntos_acumulados = puntos_acumulados + floor(v_tot * v_ppl)::int
       WHERE complejo_id = p_complejo AND cliente_id = p_cliente AND estado = 'ACTIVA';
    END IF;
  END IF;
  RETURN v_orden;
END $$;

CREATE OR REPLACE PROCEDURE sp_anular_venta_dulceria(p_complejo int, p_orden bigint)
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE ordenes_dulceria SET estado = 'ANULADA', fecha_modificacion = now()
   WHERE complejo_id = p_complejo AND orden_dulceria_id = p_orden AND estado = 'PAGADA';
  IF NOT FOUND THEN RAISE EXCEPTION 'Orden inexistente o ya anulada'; END IF;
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
