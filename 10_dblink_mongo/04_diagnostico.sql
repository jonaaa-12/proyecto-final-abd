SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
WHENEVER SQLERROR CONTINUE
PROMPT == filas de muestra ==
SELECT * FROM src_resenas WHERE ROWNUM <= 3;
PROMPT == count ==
SELECT COUNT(*) n FROM src_resenas;
SELECT COUNT(*) n FROM "v_dwh_resenas"@lnk_mongo;
SELECT COUNT(*) n FROM src_promociones;
PROMPT == prueba directa a tabla foranea ==
SELECT COUNT(*) n FROM "f_promociones_cupones"@lnk_mongo;
PROMPT == link ==
SELECT db_link, host FROM user_db_links;
EXIT
