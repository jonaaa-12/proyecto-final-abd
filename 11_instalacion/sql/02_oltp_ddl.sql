SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
-- =====================================================================
-- OLTP_CINE_OPERACIONES (Oracle)  -- ejecutar como CINE_OLTP
-- Cartelera, funciones, dulceria (catalogo e inventario) y administracion
-- Llaves de negocio compartidas con Postgres/Citus y Mongo:
--   complejo_id, sala_id, pelicula_id, funcion_id, producto_id
-- Los IDs de carga masiva los asigna el generador (< 1,000,000);
-- los procedimientos usan secuencias que arrancan en 1,000,000.
-- =====================================================================
CREATE TABLE complejos (
  complejo_id     NUMBER(10)    PRIMARY KEY,
  nombre          VARCHAR2(100) NOT NULL,
  ciudad          VARCHAR2(60)  NOT NULL,
  region          VARCHAR2(60)  NOT NULL,
  direccion       VARCHAR2(200),
  fecha_apertura  DATE          NOT NULL,
  activo          NUMBER(1)     DEFAULT 1 NOT NULL CHECK (activo IN (0,1))
);
CREATE TABLE salas (
  sala_id      NUMBER(10) PRIMARY KEY,
  complejo_id  NUMBER(10) NOT NULL REFERENCES complejos(complejo_id),
  numero_sala  NUMBER(3)  NOT NULL,
  tipo_sala    VARCHAR2(10) NOT NULL CHECK (tipo_sala IN ('2D','3D','IMAX','VIP')),
  capacidad    NUMBER(4)  NOT NULL CHECK (capacidad > 0),
  CONSTRAINT uq_sala_complejo UNIQUE (complejo_id, numero_sala)
);
CREATE TABLE distribuidoras (
  distribuidora_id    NUMBER(10) PRIMARY KEY,
  nombre              VARCHAR2(100) NOT NULL,
  pais                VARCHAR2(60)  NOT NULL,
  porcentaje_regalia  NUMBER(5,2)   NOT NULL CHECK (porcentaje_regalia BETWEEN 0 AND 100)
);
CREATE TABLE peliculas (
  pelicula_id       NUMBER(10) PRIMARY KEY,
  distribuidora_id  NUMBER(10) NOT NULL REFERENCES distribuidoras(distribuidora_id),
  titulo            VARCHAR2(150) NOT NULL,
  genero            VARCHAR2(40)  NOT NULL,
  clasificacion     VARCHAR2(10)  NOT NULL,
  duracion_min      NUMBER(4)     NOT NULL CHECK (duracion_min > 0),
  fecha_estreno     DATE          NOT NULL
);
CREATE TABLE funciones (
  funcion_id         NUMBER(12) PRIMARY KEY,
  complejo_id        NUMBER(10) NOT NULL REFERENCES complejos(complejo_id),
  sala_id            NUMBER(10) NOT NULL REFERENCES salas(sala_id),
  pelicula_id        NUMBER(10) NOT NULL REFERENCES peliculas(pelicula_id),
  fecha_hora_inicio  TIMESTAMP  NOT NULL,
  precio_base        NUMBER(8,2) NOT NULL CHECK (precio_base >= 0),
  idioma             VARCHAR2(20) NOT NULL CHECK (idioma IN ('Doblada','Subtitulada','Original')),
  estado             VARCHAR2(12) DEFAULT 'PROGRAMADA' NOT NULL
                     CHECK (estado IN ('PROGRAMADA','CANCELADA'))
);
CREATE TABLE empleados (
  empleado_id    NUMBER(10) PRIMARY KEY,
  complejo_id    NUMBER(10) NOT NULL REFERENCES complejos(complejo_id),
  nombre         VARCHAR2(100) NOT NULL,
  puesto         VARCHAR2(60)  NOT NULL,
  salario        NUMBER(10,2)  NOT NULL CHECK (salario >= 0),
  fecha_ingreso  DATE          NOT NULL
);
CREATE TABLE proveedores (
  proveedor_id  NUMBER(10) PRIMARY KEY,
  nombre        VARCHAR2(100) NOT NULL,
  contacto      VARCHAR2(100),
  categoria     VARCHAR2(40)  NOT NULL
);
CREATE TABLE productos_dulceria (
  producto_id     NUMBER(10) PRIMARY KEY,
  proveedor_id    NUMBER(10) NOT NULL REFERENCES proveedores(proveedor_id),
  nombre          VARCHAR2(100) NOT NULL,
  categoria       VARCHAR2(10)  NOT NULL CHECK (categoria IN ('Combo','Bebida','Snack')),
  costo_unitario  NUMBER(8,2)   NOT NULL CHECK (costo_unitario >= 0),
  precio_venta    NUMBER(8,2)   NOT NULL CHECK (precio_venta >= 0)
);
CREATE TABLE compras_inventario (
  compra_id     NUMBER(12) PRIMARY KEY,
  complejo_id   NUMBER(10) NOT NULL REFERENCES complejos(complejo_id),
  proveedor_id  NUMBER(10) NOT NULL REFERENCES proveedores(proveedor_id),
  producto_id   NUMBER(10) NOT NULL REFERENCES productos_dulceria(producto_id),
  empleado_id   NUMBER(10) NOT NULL REFERENCES empleados(empleado_id),
  fecha_compra  DATE       NOT NULL,
  cantidad      NUMBER(8)  NOT NULL CHECK (cantidad > 0),
  costo_total   NUMBER(12,2) NOT NULL CHECK (costo_total >= 0),
  estado        VARCHAR2(10) DEFAULT 'ACTIVA' NOT NULL CHECK (estado IN ('ACTIVA','ANULADA'))
);
-- Existencias por complejo (se actualiza con las compras)
CREATE TABLE inventario_dulceria (
  complejo_id  NUMBER(10) NOT NULL REFERENCES complejos(complejo_id),
  producto_id  NUMBER(10) NOT NULL REFERENCES productos_dulceria(producto_id),
  existencia   NUMBER(10) DEFAULT 0 NOT NULL CHECK (existencia >= 0),
  CONSTRAINT pk_inventario PRIMARY KEY (complejo_id, producto_id)
);
-- Indices sobre llaves foraneas y fechas de consulta
CREATE INDEX ix_salas_complejo      ON salas(complejo_id);
CREATE INDEX ix_peliculas_distrib   ON peliculas(distribuidora_id);
CREATE INDEX ix_funciones_complejo  ON funciones(complejo_id, fecha_hora_inicio);
CREATE INDEX ix_funciones_sala      ON funciones(sala_id, fecha_hora_inicio);
CREATE INDEX ix_funciones_pelicula  ON funciones(pelicula_id);
CREATE INDEX ix_empleados_complejo  ON empleados(complejo_id);
CREATE INDEX ix_productos_prov      ON productos_dulceria(proveedor_id);
CREATE INDEX ix_compras_fecha       ON compras_inventario(fecha_compra);
CREATE INDEX ix_compras_complejo    ON compras_inventario(complejo_id, producto_id);
-- Secuencias para los procedimientos (los IDs masivos van por debajo de 1,000,000)
CREATE SEQUENCE seq_pelicula START WITH 1000000 NOCACHE;
CREATE SEQUENCE seq_funcion  START WITH 1000000 NOCACHE;
CREATE SEQUENCE seq_compra   START WITH 1000000 NOCACHE;
EXIT
