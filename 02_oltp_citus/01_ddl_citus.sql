-- =====================================================================
-- oltp_cine_taquilla (PostgreSQL + Citus)
-- Conectar a la base oltp_cine_taquilla en el coordinador (localhost:5432)
-- Shard key: complejo_id (todas las tablas distribuidas estan colocadas)
-- =====================================================================
SET citus.shard_count = 8;

-- ---------- Tablas de referencia (replicadas en todos los nodos) ----------
CREATE TABLE cat_canal_venta   (canal  text PRIMARY KEY);
CREATE TABLE cat_metodo_pago   (metodo text PRIMARY KEY);
CREATE TABLE cat_tipo_entrada  (tipo   text PRIMARY KEY);
CREATE TABLE cat_nivel_vip     (nivel  text PRIMARY KEY, puntos_por_lempira numeric(4,2) NOT NULL);

INSERT INTO cat_canal_venta  VALUES ('Web'),('App'),('Taquilla');
INSERT INTO cat_metodo_pago  VALUES ('Efectivo'),('Tarjeta'),('Transferencia'),('Puntos');
INSERT INTO cat_tipo_entrada VALUES ('Adulto'),('Niño'),('TerceraEdad'),('VIP');
INSERT INTO cat_nivel_vip    VALUES ('Plata',0.05),('Oro',0.10),('Platino',0.15);

SELECT create_reference_table('cat_canal_venta');
SELECT create_reference_table('cat_metodo_pago');
SELECT create_reference_table('cat_tipo_entrada');
SELECT create_reference_table('cat_nivel_vip');

-- ---------- Tablas distribuidas ----------
CREATE TABLE clientes (
  cliente_id      bigint  NOT NULL,
  complejo_id     integer NOT NULL,
  nombre          text    NOT NULL,
  email           text    NOT NULL,
  genero          char(1) CHECK (genero IN ('M','F','O')),
  fecha_nacimiento date,
  fecha_registro  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (complejo_id, cliente_id),
  UNIQUE (complejo_id, email)
);

CREATE TABLE membresias_vip (
  membresia_id      bigint  NOT NULL,
  complejo_id       integer NOT NULL,
  cliente_id        bigint  NOT NULL,
  nivel             text    NOT NULL,
  puntos_acumulados integer NOT NULL DEFAULT 0 CHECK (puntos_acumulados >= 0),
  fecha_inicio      date    NOT NULL,
  estado            text    NOT NULL DEFAULT 'ACTIVA' CHECK (estado IN ('ACTIVA','VENCIDA','CANCELADA')),
  PRIMARY KEY (complejo_id, membresia_id)
);

CREATE TABLE ordenes_taquilla (
  orden_taquilla_id bigint  NOT NULL,
  complejo_id       integer NOT NULL,
  cliente_id        bigint,                      -- NULL = venta sin registro
  funcion_id        bigint  NOT NULL,            -- referencia logica a Oracle FUNCIONES
  canal_venta       text    NOT NULL,
  metodo_pago       text    NOT NULL,
  fecha_compra      timestamptz NOT NULL,
  total_boletos     integer NOT NULL CHECK (total_boletos > 0),
  subtotal          numeric(12,2) NOT NULL,
  impuestos         numeric(12,2) NOT NULL,
  total             numeric(12,2) NOT NULL,
  estado            text    NOT NULL DEFAULT 'PAGADA' CHECK (estado IN ('PAGADA','ANULADA')),
  fecha_modificacion timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (complejo_id, orden_taquilla_id)
);

CREATE TABLE detalle_boletos (
  boleto_id         bigint  NOT NULL,
  complejo_id       integer NOT NULL,
  orden_taquilla_id bigint  NOT NULL,
  funcion_id        bigint  NOT NULL,            -- denormalizado para evitar doble venta de asiento
  fila_asiento      char(1) NOT NULL,
  numero_asiento    integer NOT NULL,
  tipo_entrada      text    NOT NULL,
  precio_unitario   numeric(10,2) NOT NULL,
  activo            boolean NOT NULL DEFAULT true,
  PRIMARY KEY (complejo_id, boleto_id)
);
-- Un asiento solo puede estar vendido una vez por funcion (mientras el boleto este activo)
CREATE UNIQUE INDEX ux_asiento_funcion
  ON detalle_boletos (complejo_id, funcion_id, fila_asiento, numero_asiento) WHERE activo;

CREATE TABLE ordenes_dulceria (
  orden_dulceria_id bigint  NOT NULL,
  complejo_id       integer NOT NULL,
  cliente_id        bigint,
  fecha_compra      timestamptz NOT NULL,
  canal_venta       text    NOT NULL,
  metodo_pago       text    NOT NULL,
  total             numeric(12,2) NOT NULL,
  estado            text    NOT NULL DEFAULT 'PAGADA' CHECK (estado IN ('PAGADA','ANULADA')),
  fecha_modificacion timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (complejo_id, orden_dulceria_id)
);

CREATE TABLE detalle_dulceria (
  detalle_id        bigint  NOT NULL,
  complejo_id       integer NOT NULL,
  orden_dulceria_id bigint  NOT NULL,
  producto_id       integer NOT NULL,            -- referencia logica a Oracle PRODUCTOS_DULCERIA
  cantidad          integer NOT NULL CHECK (cantidad > 0),
  precio_unitario   numeric(10,2) NOT NULL,
  subtotal          numeric(12,2) NOT NULL,
  PRIMARY KEY (complejo_id, detalle_id)
);

SELECT create_distributed_table('clientes',         'complejo_id');
SELECT create_distributed_table('membresias_vip',   'complejo_id', colocate_with => 'clientes');
SELECT create_distributed_table('ordenes_taquilla', 'complejo_id', colocate_with => 'clientes');
SELECT create_distributed_table('detalle_boletos',  'complejo_id', colocate_with => 'clientes');
SELECT create_distributed_table('ordenes_dulceria', 'complejo_id', colocate_with => 'clientes');
SELECT create_distributed_table('detalle_dulceria', 'complejo_id', colocate_with => 'clientes');

-- ---------- Llaves foraneas (despues de distribuir; todas incluyen complejo_id) ----------
ALTER TABLE membresias_vip   ADD FOREIGN KEY (complejo_id, cliente_id)         REFERENCES clientes(complejo_id, cliente_id);
ALTER TABLE membresias_vip   ADD FOREIGN KEY (nivel)                           REFERENCES cat_nivel_vip(nivel);
ALTER TABLE ordenes_taquilla ADD FOREIGN KEY (complejo_id, cliente_id)         REFERENCES clientes(complejo_id, cliente_id);
ALTER TABLE ordenes_taquilla ADD FOREIGN KEY (canal_venta)                     REFERENCES cat_canal_venta(canal);
ALTER TABLE ordenes_taquilla ADD FOREIGN KEY (metodo_pago)                     REFERENCES cat_metodo_pago(metodo);
ALTER TABLE detalle_boletos  ADD FOREIGN KEY (complejo_id, orden_taquilla_id)  REFERENCES ordenes_taquilla(complejo_id, orden_taquilla_id);
ALTER TABLE detalle_boletos  ADD FOREIGN KEY (tipo_entrada)                    REFERENCES cat_tipo_entrada(tipo);
ALTER TABLE ordenes_dulceria ADD FOREIGN KEY (complejo_id, cliente_id)         REFERENCES clientes(complejo_id, cliente_id);
ALTER TABLE ordenes_dulceria ADD FOREIGN KEY (canal_venta)                     REFERENCES cat_canal_venta(canal);
ALTER TABLE ordenes_dulceria ADD FOREIGN KEY (metodo_pago)                     REFERENCES cat_metodo_pago(metodo);
ALTER TABLE detalle_dulceria ADD FOREIGN KEY (complejo_id, orden_dulceria_id)  REFERENCES ordenes_dulceria(complejo_id, orden_dulceria_id);

-- ---------- Indices para ETL incremental y consultas ----------
CREATE INDEX ix_ord_taq_mod   ON ordenes_taquilla (fecha_modificacion);
CREATE INDEX ix_ord_taq_fecha ON ordenes_taquilla (fecha_compra);
CREATE INDEX ix_ord_dul_mod   ON ordenes_dulceria (fecha_modificacion);
CREATE INDEX ix_ord_dul_fecha ON ordenes_dulceria (fecha_compra);
CREATE INDEX ix_boletos_orden ON detalle_boletos  (complejo_id, orden_taquilla_id);
CREATE INDEX ix_det_dul_orden ON detalle_dulceria (complejo_id, orden_dulceria_id);
CREATE INDEX ix_clientes_reg  ON clientes (fecha_registro);

-- ---------- Secuencias para los procedimientos (IDs masivos < 1,000,000) ----------
CREATE SEQUENCE seq_cliente    AS bigint START 1000000;
CREATE SEQUENCE seq_membresia  AS bigint START 1000000;
CREATE SEQUENCE seq_orden_taq  AS bigint START 1000000;
CREATE SEQUENCE seq_boleto     AS bigint START 1000000;
CREATE SEQUENCE seq_orden_dul  AS bigint START 1000000;
CREATE SEQUENCE seq_detalle_dul AS bigint START 1000000;
