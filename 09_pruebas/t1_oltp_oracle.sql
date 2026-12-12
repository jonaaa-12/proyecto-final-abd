SET LINESIZE 200 PAGESIZE 200 FEEDBACK OFF SERVEROUTPUT ON
COLUMN tabla FORMAT A25
PROMPT ===== T1 OLTP ORACLE: conteos =====
SELECT 'complejos' tabla, COUNT(*) n FROM complejos UNION ALL SELECT 'salas', COUNT(*) FROM salas UNION ALL
SELECT 'peliculas', COUNT(*) FROM peliculas UNION ALL SELECT 'funciones', COUNT(*) FROM funciones UNION ALL
SELECT 'empleados', COUNT(*) FROM empleados UNION ALL SELECT 'proveedores', COUNT(*) FROM proveedores UNION ALL
SELECT 'productos_dulceria', COUNT(*) FROM productos_dulceria UNION ALL SELECT 'compras_inventario', COUNT(*) FROM compras_inventario UNION ALL
SELECT 'inventario_dulceria', COUNT(*) FROM inventario_dulceria;
PROMPT ===== T1 OLTP ORACLE: objetos invalidos (debe salir 0) =====
SELECT COUNT(*) invalidos FROM user_objects WHERE status <> 'VALID';
PROMPT ===== T1 OLTP ORACLE: procedimientos =====
SELECT object_name, status FROM user_objects WHERE object_type = 'PROCEDURE' ORDER BY 1;
PROMPT ===== T1 OLTP ORACLE: prueba sp_funcion_consultar y sp_inventario_consultar =====
DECLARE c SYS_REFCURSOR; n NUMBER := 0; v_cplx NUMBER;
BEGIN
  SELECT MIN(complejo_id) INTO v_cplx FROM complejos;
  sp_inventario_consultar(v_cplx, c);
  DBMS_OUTPUT.PUT_LINE('sp_inventario_consultar OK (cursor abierto)'); CLOSE c;
  sp_funcion_consultar(v_cplx, SYSDATE - 30, SYSDATE + 30, c);
  DBMS_OUTPUT.PUT_LINE('sp_funcion_consultar OK (cursor abierto)'); CLOSE c;
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('FALLA: ' || SQLERRM);
END;
/
EXIT
