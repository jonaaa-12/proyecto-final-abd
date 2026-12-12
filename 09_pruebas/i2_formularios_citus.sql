-- Pruebas funcionales de los formularios 4-5 (Postgres/Citus). Recibe -v fun=<funcion creada en Oracle>.
\pset footer off
\pset tuples_only on
\echo ===== FORMULARIO 4: Clientes y membresias VIP =====
SELECT 'qa.' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISS') || '@demo.hn' AS email \gset
SELECT sp_cliente_insertar(1, 'QA Cliente Ingeniero', :'email', 'F', DATE '1995-05-05') AS cli \gset
SELECT set_config('qa.cli', :'cli', false) AS g1, set_config('qa.email', :'email', false) AS g2, set_config('qa.fun', :'fun', false) AS g3 \gset
SELECT '[OK]    sp_cliente_insertar crea cliente id=' || :'cli';
DO $$ BEGIN
  PERFORM sp_cliente_insertar(1, 'QA dup', current_setting('qa.email'), 'F', NULL);
  RAISE NOTICE '[FALLA] acepto correo duplicado';
EXCEPTION WHEN others THEN RAISE NOTICE '[OK]    correo duplicado rechazado: %', SQLERRM; END $$;
CALL sp_cliente_actualizar(1, :cli, 'QA Cliente Ingeniero (editado)', :'email');
SELECT CASE WHEN count(*) = 1 THEN '[OK]    sp_cliente_actualizar guarda el nombre' ELSE '[FALLA] no actualizo el nombre' END
  FROM clientes WHERE complejo_id = 1 AND cliente_id = :cli AND nombre LIKE '%(editado)';
SELECT sp_membresia_afiliar(1, :cli, 'Oro') AS mem \gset
SELECT '[OK]    sp_membresia_afiliar crea membresia Oro id=' || :'mem';
DO $$ BEGIN
  PERFORM sp_membresia_afiliar(1, current_setting('qa.cli')::bigint, 'Plata');
  RAISE NOTICE '[FALLA] permitio segunda membresia activa';
EXCEPTION WHEN others THEN RAISE NOTICE '[OK]    segunda membresia activa rechazada: %', SQLERRM; END $$;
SELECT CASE WHEN count(*) = 1 THEN '[OK]    sp_cliente_consultar encuentra al cliente con nivel Oro' ELSE '[FALLA] sp_cliente_consultar' END
  FROM sp_cliente_consultar(1, 'QA Cliente Ingeniero') WHERE nivel = 'Oro';

\echo ===== FORMULARIO 5: Punto de venta - taquilla =====
SELECT sp_venta_boletos(1, :cli, :fun, 'Web', 'Tarjeta',
  '[{"fila":"A","numero":1,"tipo":"Adulto","precio":120},{"fila":"A","numero":2,"tipo":"TerceraEdad","precio":80}]') AS orda \gset
SELECT CASE WHEN total = 230 AND impuestos = 30 AND total_boletos = 2
            THEN '[OK]    sp_venta_boletos orden=' || orden_taquilla_id || ' subtotal 200 + ISV 15% = 230'
            ELSE '[FALLA] totales incorrectos: ' || total END
  FROM ordenes_taquilla WHERE complejo_id = 1 AND orden_taquilla_id = :orda;
SELECT CASE WHEN puntos_acumulados = 23 THEN '[OK]    puntos VIP Oro (10%) = 23' ELSE '[FALLA] puntos = ' || puntos_acumulados END
  FROM membresias_vip WHERE complejo_id = 1 AND membresia_id = :mem;
DO $$ BEGIN
  PERFORM sp_venta_boletos(1, NULL, current_setting('qa.fun')::bigint, 'Taquilla', 'Efectivo', '[{"fila":"A","numero":1,"tipo":"Adulto","precio":120}]');
  RAISE NOTICE '[FALLA] vendio dos veces el asiento A1';
EXCEPTION WHEN others THEN RAISE NOTICE '[OK]    asiento A1 ya vendido rechazado: %', SQLERRM; END $$;
DO $$ BEGIN
  PERFORM sp_venta_boletos(1, NULL, current_setting('qa.fun')::bigint, 'Taquilla', 'Efectivo', '[]');
  RAISE NOTICE '[FALLA] acepto venta sin boletos';
EXCEPTION WHEN others THEN RAISE NOTICE '[OK]    venta sin boletos rechazada: %', SQLERRM; END $$;
SELECT sp_venta_boletos(1, :cli, :fun, 'App', 'Tarjeta', '[{"fila":"A","numero":3,"tipo":"Adulto","precio":120}]') AS ordb \gset
CALL sp_anular_venta_boletos(1, :ordb);
SELECT CASE WHEN o.estado = 'ANULADA' AND NOT b.activo THEN '[OK]    sp_anular_venta_boletos orden=' || :ordb || ' anulada y boleto inactivo'
            ELSE '[FALLA] anulacion incompleta' END
  FROM ordenes_taquilla o JOIN detalle_boletos b ON b.complejo_id = o.complejo_id AND b.orden_taquilla_id = o.orden_taquilla_id
 WHERE o.complejo_id = 1 AND o.orden_taquilla_id = :ordb;
SELECT CASE WHEN puntos_acumulados = 23 THEN '[OK]    la anulacion devuelve los puntos (quedan 23)' ELSE '[FALLA] puntos tras anular = ' || puntos_acumulados END
  FROM membresias_vip WHERE complejo_id = 1 AND membresia_id = :mem;
SELECT set_config('qa.ordb', :'ordb', false) AS g4 \gset
DO $$ BEGIN
  CALL sp_anular_venta_boletos(1, current_setting('qa.ordb')::bigint);
  RAISE NOTICE '[FALLA] anulo dos veces';
EXCEPTION WHEN others THEN RAISE NOTICE '[OK]    anular orden ya anulada rechazado: %', SQLERRM; END $$;
SELECT sp_venta_boletos(1, NULL, :fun, 'Taquilla', 'Efectivo', '[{"fila":"A","numero":3,"tipo":"Adulto","precio":120}]') AS ordc \gset
SELECT '[OK]    el asiento A3 se puede revender tras la anulacion (orden=' || :'ordc' || ')';
SELECT CASE WHEN count(*) = 2 THEN '[OK]    sp_orden_boletos_consultar devuelve 2 boletos' ELSE '[FALLA] consulta de orden' END
  FROM sp_orden_boletos_consultar(1, :orda);

\echo ===== FORMULARIO 5: Punto de venta - dulceria =====
SELECT sp_venta_dulceria(1, :cli, 'Taquilla', 'Efectivo',
  '[{"producto_id":1,"cantidad":2,"precio":95},{"producto_id":2,"cantidad":1,"precio":40}]') AS ordd \gset
SELECT CASE WHEN total = 230 THEN '[OK]    sp_venta_dulceria orden=' || orden_dulceria_id || ' total 2x95 + 1x40 = 230' ELSE '[FALLA] total dulceria ' || total END
  FROM ordenes_dulceria WHERE complejo_id = 1 AND orden_dulceria_id = :ordd;
SELECT sp_venta_dulceria(1, NULL, 'App', 'Tarjeta', '[{"producto_id":3,"cantidad":1,"precio":50}]') AS orde \gset
CALL sp_anular_venta_dulceria(1, :orde);
SELECT CASE WHEN estado = 'ANULADA' THEN '[OK]    sp_anular_venta_dulceria orden=' || :orde ELSE '[FALLA] no anulo dulceria' END
  FROM ordenes_dulceria WHERE complejo_id = 1 AND orden_dulceria_id = :orde;
SELECT CASE WHEN count(*) >= 2 THEN '[OK]    sp_venta_dulceria_consultar lista las ventas de hoy' ELSE '[FALLA] consulta dulceria' END
  FROM sp_venta_dulceria_consultar(1, current_date, current_date);
CALL sp_membresia_cambiar_estado(1, :mem, 'VENCIDA');
CALL sp_membresia_cambiar_estado(1, :mem, 'ACTIVA');
SELECT CASE WHEN estado = 'ACTIVA' THEN '[OK]    sp_membresia_cambiar_estado (VENCIDA -> ACTIVA)' ELSE '[FALLA] cambio de estado' END
  FROM membresias_vip WHERE complejo_id = 1 AND membresia_id = :mem;

\echo ===== CITUS: distribucion de shards =====
\pset tuples_only off
SELECT nodename, count(*) AS shards FROM citus_shards GROUP BY nodename ORDER BY 1;
SELECT 'QA_CLIENTE=' || :'cli' AS id UNION ALL SELECT 'QA_MEMBRESIA=' || :'mem' UNION ALL SELECT 'QA_ORDEN_A=' || :'orda'
UNION ALL SELECT 'QA_ORDEN_B=' || :'ordb' UNION ALL SELECT 'QA_ORDEN_C=' || :'ordc' UNION ALL SELECT 'QA_DULCE_D=' || :'ordd' UNION ALL SELECT 'QA_DULCE_E=' || :'orde';
