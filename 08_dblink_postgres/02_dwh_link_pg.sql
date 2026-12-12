-- DB Link heterogeneo Oracle DWH -> Postgres/Citus a traves de Oracle Database Gateway for ODBC.
-- Ejecutar como SYSTEM en el DWH (sqlplus). El link queda en el esquema dwh_cine.
SET DEFINE OFF
SET SERVEROUTPUT ON
WHENEVER SQLERROR CONTINUE
ALTER SESSION SET CURRENT_SCHEMA = dwh_cine;
BEGIN
  dwh_cine.sp_crear_link('LNK_PG', '"postgres"', 'postgres',
    '(DESCRIPTION=(ADDRESS=(PROTOCOL=tcp)(HOST=gateway-pg)(PORT=1520))(CONNECT_DATA=(SID=YORA))(HS=OK))');
END;
/
-- Prueba del link
-- (la prueba va despues: el link es privado de dwh_cine, SYSTEM no lo ve directo)
-- Vistas fuente en el DWH: mismas columnas que tenian las tablas externas, pero leidas por DB Link
CREATE OR REPLACE VIEW src_clientes AS SELECT "cliente_id" cliente_id, "complejo_id" complejo_id, "nombre" nombre, "email" email, "genero" genero, "fecha_nacimiento" fecha_nacimiento, "fecha_registro" fecha_registro FROM "v_dwh_clientes"@lnk_pg;
CREATE OR REPLACE VIEW src_membresias AS SELECT "membresia_id" membresia_id, "complejo_id" complejo_id, "cliente_id" cliente_id, "nivel" nivel, "puntos" puntos, "fecha_inicio" fecha_inicio, "estado" estado FROM "v_dwh_membresias"@lnk_pg;
CREATE OR REPLACE VIEW src_taquilla AS SELECT "complejo_id" complejo_id, "boleto_id" boleto_id, "orden_id" orden_id, "funcion_id" funcion_id, "tipo_entrada" tipo_entrada, "precio" precio, "activo" activo, "cliente_id" cliente_id, "canal" canal, "metodo" metodo, "fecha_compra" fecha_compra, "estado" estado, "fecha_mod" fecha_mod, "impuesto" impuesto FROM "v_dwh_taquilla"@lnk_pg;
CREATE OR REPLACE VIEW src_dulceria AS SELECT "complejo_id" complejo_id, "detalle_id" detalle_id, "orden_id" orden_id, "producto_id" producto_id, "cantidad" cantidad, "precio" precio, "subtotal" subtotal, "cliente_id" cliente_id, "canal" canal, "metodo" metodo, "fecha_compra" fecha_compra, "estado" estado, "fecha_mod" fecha_mod FROM "v_dwh_dulceria"@lnk_pg;
CREATE OR REPLACE VIEW src_ocupacion AS SELECT "funcion_id" funcion_id, "vendidos" vendidos, "ingresos" ingresos FROM "v_dwh_ocupacion"@lnk_pg;
SELECT 'src_clientes' v, COUNT(*) n FROM src_clientes UNION ALL
SELECT 'src_membresias', COUNT(*) FROM src_membresias UNION ALL
SELECT 'src_taquilla', COUNT(*) FROM src_taquilla UNION ALL
SELECT 'src_dulceria', COUNT(*) FROM src_dulceria UNION ALL
SELECT 'src_ocupacion', COUNT(*) FROM src_ocupacion;
EXIT
