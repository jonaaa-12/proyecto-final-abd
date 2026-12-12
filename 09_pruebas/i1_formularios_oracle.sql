-- Pruebas funcionales de los formularios 1-3 (Oracle OLTP, usuario cine_oltp).
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF
DECLARE
  v_dist NUMBER; v_peli NUMBER; v_sala NUMBER; v_sala_otro NUMBER; v_fun NUMBER; v_fun2 NUMBER; v_tmp NUMBER;
  v_prod NUMBER; v_prov NUMBER; v_emp NUMBER; v_compra NUMBER; v_compra2 NUMBER;
  v_ex0 NUMBER; v_ex1 NUMBER; v_ex2 NUMBER; v_ini DATE; c SYS_REFCURSOR; n_ok NUMBER := 0; n_ko NUMBER := 0;
  PROCEDURE ok(m VARCHAR2) IS BEGIN n_ok := n_ok + 1; DBMS_OUTPUT.PUT_LINE('[OK]    ' || m); END;
  PROCEDURE ko(m VARCHAR2) IS BEGIN n_ko := n_ko + 1; DBMS_OUTPUT.PUT_LINE('[FALLA] ' || m); END;
  PROCEDURE espera(p_code NUMBER, p_txt VARCHAR2) IS
  BEGIN IF SQLCODE = p_code THEN ok(p_txt || ' -> rechazado con ORA' || p_code); ELSE ko(p_txt || ' -> error inesperado: ' || SQLERRM); END IF; END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== FORMULARIO 1: Cartelera (peliculas) =====');
  SELECT MIN(distribuidora_id) INTO v_dist FROM distribuidoras;
  sp_pelicula_insertar(v_dist, 'QA Pelicula de prueba', 'Drama', 'B', 95, TRUNC(SYSDATE), v_peli);
  ok('sp_pelicula_insertar crea pelicula id=' || v_peli);
  sp_pelicula_actualizar(v_peli, 'QA Pelicula de prueba (editada)', 'Drama', 'B', 100);
  SELECT COUNT(*) INTO v_tmp FROM peliculas WHERE pelicula_id = v_peli AND duracion_min = 100 AND titulo LIKE '%(editada)';
  IF v_tmp = 1 THEN ok('sp_pelicula_actualizar guarda titulo y duracion'); ELSE ko('sp_pelicula_actualizar no actualizo'); END IF;
  BEGIN sp_pelicula_insertar(v_dist, 'QA invalida', 'Drama', 'B', 0, SYSDATE, v_tmp); ko('acepto duracion 0');
  EXCEPTION WHEN OTHERS THEN espera(-20001, 'Pelicula con duracion 0'); END;
  BEGIN sp_pelicula_actualizar(-1, 'x', 'x', 'B', 90); ko('actualizo pelicula inexistente');
  EXCEPTION WHEN OTHERS THEN espera(-20002, 'Actualizar pelicula inexistente'); END;

  DBMS_OUTPUT.PUT_LINE('===== FORMULARIO 2: Programacion de funciones =====');
  SELECT MIN(sala_id) INTO v_sala FROM salas WHERE complejo_id = 1;
  SELECT MIN(sala_id) INTO v_sala_otro FROM salas WHERE complejo_id = 2;
  v_ini := TRUNC(SYSDATE) + 1 + 7/24;
  FOR d IN 0 .. 30 LOOP
    BEGIN sp_funcion_programar(1, v_sala, v_peli, v_ini + d, 90, 'Subtitulada', v_fun); v_ini := v_ini + d; EXIT;
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20004 THEN RAISE; END IF; END;
  END LOOP;
  ok('sp_funcion_programar crea funcion id=' || v_fun || ' el ' || TO_CHAR(v_ini, 'YYYY-MM-DD HH24:MI'));
  BEGIN sp_funcion_programar(1, v_sala, v_peli, v_ini + 30/1440, 90, 'Subtitulada', v_tmp); ko('acepto funcion traslapada');
  EXCEPTION WHEN OTHERS THEN espera(-20004, 'Funcion traslapada en la misma sala'); END;
  BEGIN sp_funcion_programar(1, v_sala_otro, v_peli, v_ini, 90, 'Subtitulada', v_tmp); ko('acepto sala de otro complejo');
  EXCEPTION WHEN OTHERS THEN espera(-20003, 'Sala de otro complejo'); END;
  sp_funcion_consultar(1, TRUNC(v_ini), TRUNC(v_ini) + 1, c); v_tmp := 0;
  CLOSE c;
  SELECT COUNT(*) INTO v_tmp FROM funciones WHERE funcion_id = v_fun AND estado = 'PROGRAMADA';
  IF v_tmp = 1 THEN ok('sp_funcion_consultar abre cursor y la funcion queda PROGRAMADA'); ELSE ko('funcion no quedo PROGRAMADA'); END IF;
  FOR d IN 300 .. 330 LOOP
    BEGIN sp_funcion_programar(1, v_sala, v_peli, TRUNC(SYSDATE) + d + 7/24, 90, 'Original', v_fun2); EXIT;
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20004 THEN RAISE; END IF; END;
  END LOOP;
  sp_funcion_cancelar(v_fun2);
  SELECT COUNT(*) INTO v_tmp FROM funciones WHERE funcion_id = v_fun2 AND estado = 'CANCELADA';
  IF v_tmp = 1 THEN ok('sp_funcion_cancelar deja la funcion CANCELADA'); ELSE ko('no se cancelo la funcion'); END IF;
  BEGIN sp_funcion_cancelar(v_fun2); ko('cancelo dos veces');
  EXCEPTION WHEN OTHERS THEN espera(-20006, 'Cancelar funcion ya cancelada'); END;

  DBMS_OUTPUT.PUT_LINE('===== FORMULARIO 3: Compras e inventario =====');
  SELECT MIN(producto_id) INTO v_prod FROM productos_dulceria;
  SELECT proveedor_id INTO v_prov FROM productos_dulceria WHERE producto_id = v_prod;
  SELECT MIN(empleado_id) INTO v_emp FROM empleados WHERE complejo_id = 1;
  SELECT NVL(MAX(existencia), 0) INTO v_ex0 FROM inventario_dulceria WHERE complejo_id = 1 AND producto_id = v_prod;
  sp_compra_registrar(1, v_prov, v_prod, v_emp, 10, 250, v_compra);
  SELECT existencia INTO v_ex1 FROM inventario_dulceria WHERE complejo_id = 1 AND producto_id = v_prod;
  IF v_ex1 = v_ex0 + 10 THEN ok('sp_compra_registrar id=' || v_compra || ' suma 10 al inventario (' || v_ex0 || ' -> ' || v_ex1 || ')');
  ELSE ko('inventario no aumento: ' || v_ex0 || ' -> ' || v_ex1); END IF;
  sp_compra_registrar(1, v_prov, v_prod, v_emp, 5, 100, v_compra2);
  sp_compra_anular(v_compra2);
  SELECT existencia INTO v_ex2 FROM inventario_dulceria WHERE complejo_id = 1 AND producto_id = v_prod;
  IF v_ex2 = v_ex1 THEN ok('sp_compra_anular id=' || v_compra2 || ' revierte el inventario (' || v_ex2 || ')');
  ELSE ko('anular no revirtio inventario: ' || v_ex2); END IF;
  BEGIN sp_compra_anular(v_compra2); ko('anulo dos veces');
  EXCEPTION WHEN OTHERS THEN espera(-20012, 'Anular compra ya anulada'); END;
  BEGIN sp_compra_registrar(1, v_prov, v_prod, v_emp, 0, 10, v_tmp); ko('acepto cantidad 0');
  EXCEPTION WHEN OTHERS THEN espera(-20010, 'Compra con cantidad 0'); END;
  sp_inventario_consultar(1, c); CLOSE c; ok('sp_inventario_consultar abre cursor');

  DBMS_OUTPUT.PUT_LINE('QA_PELICULA=' || v_peli);
  DBMS_OUTPUT.PUT_LINE('QA_FUNCION=' || v_fun);
  DBMS_OUTPUT.PUT_LINE('QA_FUNCION_CANCELADA=' || v_fun2);
  DBMS_OUTPUT.PUT_LINE('QA_COMPRA=' || v_compra);
  DBMS_OUTPUT.PUT_LINE('QA_COMPRA_ANULADA=' || v_compra2);
  DBMS_OUTPUT.PUT_LINE('RESUMEN ORACLE: OK=' || n_ok || ' FALLAS=' || n_ko);
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[FALLA] error no controlado: ' || SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
END;
/
EXIT
