SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
-- Vistas para Power BI sobre el DWH_CINE. Ejecutar como SYSTEM.
ALTER SESSION SET CURRENT_SCHEMA = dwh_cine;
DROP VIEW v_test_link;
CREATE OR REPLACE VIEW v_rpt1_ingresos_pelicula AS SELECT p.titulo, p.genero, p.clasificacion, COUNT(*) boletos, SUM(f.precio) ingresos FROM fact_venta_taquilla f JOIN dim_pelicula p ON p.pelicula_key = f.pelicula_key WHERE f.estado = 'PAGADA' GROUP BY p.titulo, p.genero, p.clasificacion;
CREATE OR REPLACE VIEW v_rpt2_ventas_mensuales AS SELECT t.anio, t.mes, t.nombre_mes, c.nombre complejo, c.ciudad, 'Taquilla' linea, SUM(f.precio) ingresos FROM fact_venta_taquilla f JOIN dim_tiempo t ON t.tiempo_key = f.tiempo_key JOIN dim_complejo c ON c.complejo_key = f.complejo_key WHERE f.estado = 'PAGADA' GROUP BY t.anio, t.mes, t.nombre_mes, c.nombre, c.ciudad UNION ALL SELECT t.anio, t.mes, t.nombre_mes, c.nombre, c.ciudad, 'Dulceria', SUM(d.subtotal) FROM fact_venta_dulceria d JOIN dim_tiempo t ON t.tiempo_key = d.tiempo_key JOIN dim_complejo c ON c.complejo_key = d.complejo_key WHERE d.estado = 'PAGADA' GROUP BY t.anio, t.mes, t.nombre_mes, c.nombre, c.ciudad;
CREATE OR REPLACE VIEW v_rpt3_ocupacion AS SELECT c.nombre complejo, s.tipo_sala, o.hora_inicio, t.nombre_dia, t.dia_semana, COUNT(*) funciones, ROUND(AVG(o.ocupacion_pct), 2) ocupacion_prom_pct, SUM(o.ingresos) ingresos FROM fact_ocupacion_funcion o JOIN dim_complejo c ON c.complejo_key = o.complejo_key JOIN dim_sala s ON s.sala_key = o.sala_key JOIN dim_tiempo t ON t.tiempo_key = o.tiempo_key WHERE o.estado = 'PROGRAMADA' GROUP BY c.nombre, s.tipo_sala, o.hora_inicio, t.nombre_dia, t.dia_semana;
CREATE OR REPLACE VIEW v_rpt4_dulceria_productos AS SELECT p.nombre producto, p.categoria, SUM(d.cantidad) unidades, SUM(d.subtotal) ingresos, SUM(d.subtotal) - SUM(d.cantidad * p.costo_unitario) margen FROM fact_venta_dulceria d JOIN dim_producto_dulceria p ON p.producto_key = d.producto_key WHERE d.estado = 'PAGADA' GROUP BY p.nombre, p.categoria;
CREATE OR REPLACE VIEW v_rpt5_satisfaccion AS SELECT p.titulo, p.genero, c.ciudad, t.anio, t.mes, COUNT(*) resenas, ROUND(AVG(r.calificacion), 2) calificacion_prom FROM fact_experiencia_resenas r JOIN dim_pelicula p ON p.pelicula_key = r.pelicula_key JOIN dim_complejo c ON c.complejo_key = r.complejo_key JOIN dim_tiempo t ON t.tiempo_key = r.tiempo_key GROUP BY p.titulo, p.genero, c.ciudad, t.anio, t.mes;
CREATE OR REPLACE VIEW v_dash1_clientes_vip AS SELECT NVL(NULLIF(m.nivel, 'Ninguna'), 'Sin membresia') nivel, cl.rango_edad, COUNT(DISTINCT f.cliente_key) clientes, COUNT(*) boletos, SUM(f.precio) gasto_taquilla FROM fact_venta_taquilla f JOIN dim_membresia m ON m.membresia_key = f.membresia_key JOIN dim_cliente cl ON cl.cliente_key = f.cliente_key WHERE f.estado = 'PAGADA' GROUP BY NVL(NULLIF(m.nivel, 'Ninguna'), 'Sin membresia'), cl.rango_edad;
CREATE OR REPLACE VIEW v_dash2_compras_proveedor AS SELECT pv.nombre proveedor, pv.categoria, t.anio, t.mes, SUM(c.cantidad) unidades, SUM(c.costo_total) costo_total FROM fact_compras_inventario c JOIN dim_proveedor pv ON pv.proveedor_key = c.proveedor_key JOIN dim_tiempo t ON t.tiempo_key = c.tiempo_key WHERE c.estado = 'ACTIVA' GROUP BY pv.nombre, pv.categoria, t.anio, t.mes;
CREATE USER bi_cine IDENTIFIED BY Bi12345;
GRANT CREATE SESSION TO bi_cine;
GRANT SELECT ON dwh_cine.v_rpt1_ingresos_pelicula TO bi_cine;
GRANT SELECT ON dwh_cine.v_rpt2_ventas_mensuales TO bi_cine;
GRANT SELECT ON dwh_cine.v_rpt3_ocupacion TO bi_cine;
GRANT SELECT ON dwh_cine.v_rpt4_dulceria_productos TO bi_cine;
GRANT SELECT ON dwh_cine.v_rpt5_satisfaccion TO bi_cine;
GRANT SELECT ON dwh_cine.v_dash1_clientes_vip TO bi_cine;
GRANT SELECT ON dwh_cine.v_dash2_compras_proveedor TO bi_cine;
EXIT
