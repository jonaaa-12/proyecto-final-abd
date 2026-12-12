SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
-- Formularios 1 y 2 (Oracle OLTP_CINE_OPERACIONES). Ejecutar como SYSTEM o cine_oltp.
ALTER SESSION SET CURRENT_SCHEMA = cine_oltp;
-- ===== FORMULARIO 1: Peliculas y programacion de funciones =====
CREATE OR REPLACE PROCEDURE sp_pelicula_insertar(
  p_distribuidora IN NUMBER, p_titulo IN VARCHAR2, p_genero IN VARCHAR2,
  p_clasificacion IN VARCHAR2, p_duracion IN NUMBER, p_estreno IN DATE, p_id OUT NUMBER) AS
BEGIN
  IF p_duracion IS NULL OR p_duracion <= 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'La duracion debe ser mayor que cero');
  END IF;
  p_id := seq_pelicula.NEXTVAL;
  INSERT INTO peliculas (pelicula_id, distribuidora_id, titulo, genero, clasificacion, duracion_min, fecha_estreno)
  VALUES (p_id, p_distribuidora, p_titulo, p_genero, p_clasificacion, p_duracion, p_estreno);
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_pelicula_actualizar(
  p_id IN NUMBER, p_titulo IN VARCHAR2, p_genero IN VARCHAR2,
  p_clasificacion IN VARCHAR2, p_duracion IN NUMBER) AS
BEGIN
  UPDATE peliculas SET titulo = p_titulo, genero = p_genero,
         clasificacion = p_clasificacion, duracion_min = p_duracion
   WHERE pelicula_id = p_id;
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'Pelicula no existe: ' || p_id);
  END IF;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_funcion_programar(
  p_complejo IN NUMBER, p_sala IN NUMBER, p_pelicula IN NUMBER,
  p_inicio IN DATE, p_precio IN NUMBER, p_idioma IN VARCHAR2, p_id OUT NUMBER) AS
  v_dur NUMBER; v_sala_complejo NUMBER; v_fin DATE; v_choques NUMBER;
BEGIN
  SELECT complejo_id INTO v_sala_complejo FROM salas WHERE sala_id = p_sala;
  IF v_sala_complejo <> p_complejo THEN
    RAISE_APPLICATION_ERROR(-20003, 'La sala no pertenece al complejo');
  END IF;
  SELECT duracion_min INTO v_dur FROM peliculas WHERE pelicula_id = p_pelicula;
  v_fin := p_inicio + (v_dur + 20) / 1440;      -- duracion + 20 min de limpieza
  SELECT COUNT(*) INTO v_choques
    FROM funciones f JOIN peliculas p ON p.pelicula_id = f.pelicula_id
   WHERE f.sala_id = p_sala AND f.estado = 'PROGRAMADA'
     AND f.fecha_hora_inicio < v_fin
     AND f.fecha_hora_inicio + (p.duracion_min + 20) / 1440 > p_inicio;
  IF v_choques > 0 THEN
    RAISE_APPLICATION_ERROR(-20004, 'La sala ya tiene una funcion en ese horario');
  END IF;
  p_id := seq_funcion.NEXTVAL;
  INSERT INTO funciones (funcion_id, complejo_id, sala_id, pelicula_id, fecha_hora_inicio, precio_base, idioma, estado)
  VALUES (p_id, p_complejo, p_sala, p_pelicula, p_inicio, p_precio, p_idioma, 'PROGRAMADA');
  COMMIT;
EXCEPTION
  WHEN NO_DATA_FOUND THEN ROLLBACK; RAISE_APPLICATION_ERROR(-20005, 'Sala o pelicula inexistente');
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_funcion_cancelar(p_id IN NUMBER) AS
BEGIN
  UPDATE funciones SET estado = 'CANCELADA' WHERE funcion_id = p_id AND estado = 'PROGRAMADA';
  IF SQL%ROWCOUNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20006, 'Funcion inexistente o ya cancelada');
  END IF;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_funcion_consultar(
  p_complejo IN NUMBER, p_desde IN DATE, p_hasta IN DATE, p_cur OUT SYS_REFCURSOR) AS
BEGIN
  OPEN p_cur FOR
    SELECT f.funcion_id, c.nombre complejo, s.numero_sala, p.titulo,
           f.fecha_hora_inicio, f.precio_base, f.idioma, f.estado
      FROM funciones f
      JOIN complejos c ON c.complejo_id = f.complejo_id
      JOIN salas s ON s.sala_id = f.sala_id
      JOIN peliculas p ON p.pelicula_id = f.pelicula_id
     WHERE f.complejo_id = p_complejo AND f.fecha_hora_inicio BETWEEN p_desde AND p_hasta
     ORDER BY f.fecha_hora_inicio;
END;
/
-- ===== FORMULARIO 2: Compras e inventario de dulceria =====
CREATE OR REPLACE PROCEDURE sp_compra_registrar(
  p_complejo IN NUMBER, p_proveedor IN NUMBER, p_producto IN NUMBER, p_empleado IN NUMBER,
  p_cantidad IN NUMBER, p_costo_total IN NUMBER, p_id OUT NUMBER) AS
BEGIN
  IF p_cantidad <= 0 OR p_costo_total < 0 THEN
    RAISE_APPLICATION_ERROR(-20010, 'Cantidad o costo invalidos');
  END IF;
  p_id := seq_compra.NEXTVAL;
  INSERT INTO compras_inventario (compra_id, complejo_id, proveedor_id, producto_id, empleado_id,
                                  fecha_compra, cantidad, costo_total, estado)
  VALUES (p_id, p_complejo, p_proveedor, p_producto, p_empleado, TRUNC(SYSDATE), p_cantidad, p_costo_total, 'ACTIVA');
  MERGE INTO inventario_dulceria i
  USING (SELECT p_complejo c, p_producto p FROM dual) s
     ON (i.complejo_id = s.c AND i.producto_id = s.p)
   WHEN MATCHED THEN UPDATE SET i.existencia = i.existencia + p_cantidad
   WHEN NOT MATCHED THEN INSERT (complejo_id, producto_id, existencia) VALUES (s.c, s.p, p_cantidad);
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_compra_anular(p_id IN NUMBER) AS
  v_c NUMBER; v_p NUMBER; v_q NUMBER; v_exist NUMBER;
BEGIN
  SELECT complejo_id, producto_id, cantidad INTO v_c, v_p, v_q
    FROM compras_inventario WHERE compra_id = p_id AND estado = 'ACTIVA' FOR UPDATE;
  SELECT existencia INTO v_exist FROM inventario_dulceria
   WHERE complejo_id = v_c AND producto_id = v_p FOR UPDATE;
  IF v_exist < v_q THEN
    RAISE_APPLICATION_ERROR(-20011, 'Existencia insuficiente para anular la compra');
  END IF;
  UPDATE inventario_dulceria SET existencia = existencia - v_q WHERE complejo_id = v_c AND producto_id = v_p;
  UPDATE compras_inventario SET estado = 'ANULADA' WHERE compra_id = p_id;
  COMMIT;
EXCEPTION
  WHEN NO_DATA_FOUND THEN ROLLBACK; RAISE_APPLICATION_ERROR(-20012, 'Compra inexistente o ya anulada');
  WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
CREATE OR REPLACE PROCEDURE sp_inventario_consultar(
  p_complejo IN NUMBER, p_cur OUT SYS_REFCURSOR) AS
BEGIN
  OPEN p_cur FOR
    SELECT i.producto_id, pr.nombre, pr.categoria, i.existencia
      FROM inventario_dulceria i JOIN productos_dulceria pr ON pr.producto_id = i.producto_id
     WHERE i.complejo_id = p_complejo ORDER BY pr.nombre;
END;
/
EXIT
