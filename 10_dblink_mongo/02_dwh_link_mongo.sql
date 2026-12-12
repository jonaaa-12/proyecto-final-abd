-- DB Link Oracle DWH -> MongoDB: Oracle -> gateway-mongo (DG4ODBC) -> Postgres mongo-fdw (mongo_fdw) -> MongoDB.
-- Ejecutar como SYSTEM en el DWH (sqlplus).
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
ALTER SESSION SET CURRENT_SCHEMA = dwh_cine;
BEGIN
  dwh_cine.sp_crear_link('LNK_MONGO', '"postgres"', 'postgres',
    '(DESCRIPTION=(ADDRESS=(PROTOCOL=tcp)(HOST=gateway-mongo)(PORT=1520))(CONNECT_DATA=(SID=YORA))(HS=OK))');
END;
/
CREATE OR REPLACE VIEW src_resenas AS SELECT "resena_id" resena_id, "pelicula_id" pelicula_id, "complejo_id" complejo_id, "cliente_id" cliente_id, "calificacion" calificacion, "num_tags" num_tags, "longitud" longitud, "fecha" fecha FROM "v_dwh_resenas"@lnk_mongo;
CREATE OR REPLACE VIEW src_promociones AS SELECT "cupon_id" cupon_id, "codigo" codigo, "tipo" tipo, "valor" valor, "aplica_a" aplica_a, "fecha_inicio" fecha_inicio, "fecha_fin" fecha_fin, "activo" activo FROM "v_dwh_promociones"@lnk_mongo;
SELECT COUNT(*) resenas FROM dwh_cine.src_resenas;
SELECT COUNT(*) promociones FROM dwh_cine.src_promociones;
EXIT
