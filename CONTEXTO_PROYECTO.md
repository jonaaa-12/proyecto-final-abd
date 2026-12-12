# Proyecto Final ABD: Mini Data Warehouse para una cadena de cines

**Curso:** Administración de Bases de Datos, UNAH (III periodo 2026)
**Docente:** Ing. Erick Vladimir Reyes Marín
**Estudiantes:** Jonathan Gabriel Ordoñez Cruz (20221004323) Y Mario David Sandrez Viera (20211021223)

Este documento explica qué hace el proyecto, cómo está armado, cómo se levanta, cómo se prueba y qué decisiones se tomaron. Sirve para la defensa y para retomar el trabajo en otra sesión.

---

## 1. Resumen

Una cadena de cines tiene tres sistemas transaccionales (OLTP) en tres motores distintos. Un Data Warehouse en Oracle los integra con 15 procesos ETL en PL/SQL, programados con Oracle Jobs. Los datos se analizan en Power BI con 5 reportes y 2 dashboards.

| Requisito del enunciado | Cómo se cumple |
|---|---|
| 3 bases transaccionales con más de 10 000 registros | Oracle (operaciones), Postgres + Citus (taquilla y dulcería), MongoDB (experiencia del cliente). Datos de `05_datos/generador.py` |
| Procedimientos para 5 formularios | 8 procedimientos en Oracle y 11 funciones o procedimientos en Citus (`04_procedimientos/`) |
| 4.ª base: DWH en Oracle alimentado por DB Links | `oracle-dwh` con esquema `DWH_CINE`. Las 3 fuentes llegan por DB Link: Oracle→Oracle (`LNK_OLTP_ORACLE`), Oracle→Postgres (`LNK_PG`, vía gateway ODBC) y Oracle→MongoDB (`LNK_MONGO`, vía gateway ODBC y `mongo_fdw`) |
| 15 ETL: 10 dimensiones volátiles y 5 hechos incrementales | `06_dwh/04_etl.sql`: MERGE en las dimensiones; marca de agua (`ETL_WATERMARK`) en los hechos; bitácora en `ETL_LOG` |
| Programación con Oracle Jobs | `JOB_ETL_DIMENSIONES` (cada 30 min) y `JOB_ETL_HECHOS` (cada 10 min) |
| 5 reportes y 2 dashboards en Power BI | `Reportes_DWH_Cine.pbix`, con 7 páginas sobre las vistas `V_RPT1..5` y `V_DASH1..2` |

---

## 2. Arquitectura

```mermaid
flowchart LR
  subgraph OLTP
    ORA[(Oracle OLTP<br/>cine_oltp<br/>:1523)]
    PG[(Postgres + Citus<br/>coordinador + 2 workers<br/>:5432)]
    MG[(MongoDB<br/>oltp_cine_experiencia<br/>:27017)]
  end
  GW[gateway-pg<br/>DG4ODBC + psqlODBC<br/>:1520]
  BR[(mongo-fdw<br/>Postgres 16 + mongo_fdw)]
  GWM[gateway-mongo<br/>DG4ODBC + psqlODBC<br/>:1520]
  EX[extractor<br/>respaldo CSV]
  CSV[/intercambio/*.csv/]
  subgraph DWH[Oracle DWH :1522 - esquema DWH_CINE]
    SRC[Vistas SRC_*]
    EXT[Tablas externas EXT_*<br/>respaldo]
    ETL[15 ETL PL/SQL<br/>+ Jobs]
    STAR[(10 dimensiones<br/>5 hechos)]
    VBI[Vistas V_RPT / V_DASH]
  end
  PBI[Power BI<br/>usuario bi_cine]

  ORA -- DB Link LNK_OLTP_ORACLE --> ETL
  PG --> GW -- DB Link LNK_PG --> SRC --> ETL
  MG --> BR --> GWM -- DB Link LNK_MONGO --> SRC
  MG -.-> EX -.-> CSV -.-> EXT
  ETL --> STAR --> VBI --> PBI
```

### Contenedores (`docker-compose.yml`)

| Servicio | Imagen | Puerto | Función |
|---|---|---|---|
| `oracle-oltp` | gvenzl/oracle-free:23-slim | 1523 | OLTP de operaciones (cartelera, funciones, dulcería, compras) |
| `oracle-dwh` | gvenzl/oracle-free:23-slim | 1522 | Data Warehouse |
| `citus-coordinator`, `citus-worker1`, `citus-worker2` | citusdata/citus:12.1 | 5432 | OLTP de taquilla, dulcería y clientes, distribuido por `complejo_id` |
| `mongo` | mongo:7 | 27017 | Reseñas, encuestas y cupones |
| `extractor` | build `07_extractor` | (ninguno) | Respaldo: exporta Mongo y Postgres a CSV cada 120 s |
| `gateway-pg` | pachot/yora-gateway | 1520 (interno) | Oracle Database Gateway for ODBC para el DB Link a Postgres |
| `mongo-fdw` | build `10_dblink_mongo` (postgres:16-trixie + `postgresql-16-mongo-fdw`) | 5432 (interno) | Puente: presenta las colecciones de Mongo como tablas foráneas (base `mongo_bridge`) |
| `gateway-mongo` | pachot/yora-gateway | 1520 (interno) | Gateway ODBC para el DB Link a Mongo (apunta a `mongo-fdw`) |

### Conexiones

| Base | Conexión | Usuario / clave |
|---|---|---|
| OLTP Oracle | `localhost:1523/FREEPDB1` | `cine_oltp` / `Cine123` (SYSTEM / `Oracle123`) |
| DWH Oracle | `localhost:1522/FREEPDB1` | `dwh_cine` / `Dwh12345`; lectura BI: `bi_cine` / `Bi12345` |
| Citus | `localhost:5432/oltp_cine_taquilla` | `postgres` / `postgres` |
| Mongo | `localhost:27017/oltp_cine_experiencia` | sin autenticación |

---

## 3. Bases transaccionales

### 3.1 Oracle OLTP: `OLTP_CINE_OPERACIONES` (esquema `CINE_OLTP`)
Tablas: `complejos`, `salas`, `distribuidoras`, `peliculas`, `funciones`, `empleados`, `proveedores`, `productos_dulceria`, `compras_inventario`, `inventario_dulceria`.
Volumen principal: unas 15 000 funciones y 12 000 compras de inventario.

### 3.2 Postgres + Citus: `oltp_cine_taquilla`
- Tablas de referencia, replicadas en todos los nodos: `cat_canal_venta`, `cat_metodo_pago`, `cat_tipo_entrada`, `cat_nivel_vip`.
- Tablas distribuidas por `complejo_id` y colocadas juntas: `clientes`, `membresias_vip`, `ordenes_taquilla`, `detalle_boletos`, `ordenes_dulceria`, `detalle_dulceria`.
- Volumen: 12 000 clientes, 3 000 membresías, 20 000 órdenes de taquilla (unos 48 800 boletos) y 18 000 órdenes de dulcería (unos 44 800 detalles).
- Un índice único parcial impide vender el mismo asiento dos veces en una función mientras el boleto esté activo.

### 3.3 MongoDB: `oltp_cine_experiencia`
Colecciones con validador `$jsonSchema`: `resenas_peliculas` (15 000), `encuestas_sala` (12 000) y `promociones_cupones` (40).

Diagramas ER completos: `docs/01_diagramas_oltp.md`.

---

## 4. Procedimientos de los 5 formularios (`04_procedimientos/`)

| Formulario | Motor | Procedimientos |
|---|---|---|
| 1. Cartelera (películas) | Oracle | `sp_pelicula_insertar`, `sp_pelicula_actualizar` |
| 2. Programación de funciones | Oracle | `sp_funcion_programar` (valida traslape: duración + 20 min de limpieza), `sp_funcion_cancelar`, `sp_funcion_consultar` |
| 3. Compras e inventario de dulcería | Oracle | `sp_compra_registrar` (MERGE al inventario), `sp_compra_anular`, `sp_inventario_consultar` |
| 4. Clientes y membresías VIP | Citus | `sp_cliente_insertar`, `sp_cliente_actualizar`, `sp_cliente_consultar`, `sp_membresia_afiliar`, `sp_membresia_cambiar_estado` |
| 5. Punto de venta (taquilla y dulcería) | Citus | `sp_venta_boletos` (JSON de boletos, ISV 15 %, puntos según nivel VIP), `sp_anular_venta_boletos`, `sp_orden_boletos_consultar`, `sp_venta_dulceria`, `sp_anular_venta_dulceria`, `sp_venta_dulceria_consultar` |

Detalle técnico: Citus devuelve las llaves duplicadas de los workers como `internal_error` (XX000), así que los manejadores capturan `unique_violation OR internal_error`.

---

## 5. Data Warehouse (`06_dwh/`)

### 5.1 Modelo (constelación de hechos)
- **10 dimensiones:** `DIM_COMPLEJO`, `DIM_SALA`, `DIM_DISTRIBUIDORA`, `DIM_PELICULA`, `DIM_EMPLEADO`, `DIM_PROVEEDOR`, `DIM_PRODUCTO_DULCERIA`, `DIM_CLIENTE`, `DIM_MEMBRESIA`, `DIM_PROMOCION`. Además está `DIM_TIEMPO` (1 827 días desde 2024-01-01), que se genera una sola vez.
- **5 hechos:** `FACT_VENTA_TAQUILLA`, `FACT_VENTA_DULCERIA`, `FACT_OCUPACION_FUNCION`, `FACT_COMPRAS_INVENTARIO`, `FACT_EXPERIENCIA_RESENAS`.
- Llaves sustitutas con IDENTITY. `DIM_CLIENTE` y `DIM_MEMBRESIA` tienen una fila 0 ("Sin registro") para ventas sin cliente.
- Diagrama: `docs/02_diagrama_dwh.md`.

### 5.2 Integración con las fuentes

| Fuente | Mecanismo | Objetos en el DWH |
|---|---|---|
| Oracle OLTP | DB Link homogéneo `LNK_OLTP_ORACLE` | `tabla@lnk_oltp_oracle` |
| Postgres/Citus | DB Link heterogéneo `LNK_PG` → `gateway-pg` (DG4ODBC, SID `YORA`, puerto 1520) → psqlODBC | Vistas `SRC_CLIENTES`, `SRC_MEMBRESIAS`, `SRC_TAQUILLA`, `SRC_DULCERIA`, `SRC_OCUPACION` sobre las vistas `v_dwh_*` de Postgres |
| MongoDB | DB Link heterogéneo `LNK_MONGO` → `gateway-mongo` (DG4ODBC) → psqlODBC → Postgres `mongo-fdw` → extensión `mongo_fdw` → MongoDB | Vistas `SRC_RESENAS`, `SRC_PROMOCIONES` sobre `v_dwh_resenas` y `v_dwh_promociones`. Respaldo: tablas externas `EXT_*` alimentadas por el `extractor` |

### 5.3 Los 15 ETL (`06_dwh/04_etl.sql`)
- **10 volátiles (dimensiones):** `sp_etl_dim_*`. Hacen MERGE (insertan lo nuevo y actualizan lo que cambió).
- **5 incrementales (hechos):** `sp_etl_fact_*`. Leen solo lo posterior a la marca de agua guardada en `ETL_WATERMARK`:
  - taquilla y dulcería, por `fecha_modificacion`;
  - reseñas, por fecha;
  - ocupación, en una ventana desde 2 días antes de la marca hasta mañana;
  - compras, con 7 días de holgura.
- Cada ETL registra inicio, fin, filas, estado (EXITO o ERROR) y mensaje en `ETL_LOG`, con una transacción autónoma para que el registro sobreviva a un ROLLBACK.
- Agrupadores: `sp_etl_dimensiones` y `sp_etl_hechos`.

### 5.4 Jobs (`06_dwh/05_jobs.sql`)
`DBMS_SCHEDULER`: `JOB_ETL_DIMENSIONES` cada 30 minutos y `JOB_ETL_HECHOS` cada 10 minutos.

### 5.5 Vistas para BI (`06_dwh/06_vistas_bi.sql` y `07_vistas_tipadas.sql`)
El usuario `bi_cine` solo tiene SELECT sobre las vistas. Las vistas convierten las columnas a `NUMBER(p,s)` porque Power BI importa un `NUMBER` sin precisión como texto.

---

## 6. Power BI (`Reportes_DWH_Cine.pbix`)

| Página | Vista | Contenido |
|---|---|---|
| R1 Ingresos por película | `V_RPT1_INGRESOS_PELICULA` | Ingresos y boletos por título |
| R2 Ventas mensuales | `V_RPT2_VENTAS_MENSUALES` | Taquilla y dulcería por mes y complejo |
| R3 Ocupación de salas | `V_RPT3_OCUPACION` | Ocupación promedio por hora y tipo de sala |
| R4 Dulcería por producto | `V_RPT4_DULCERIA_PRODUCTOS` | Ingresos y margen por producto |
| R5 Satisfacción por género | `V_RPT5_SATISFACCION` | Calificación promedio por género |
| D1 Dashboard Clientes VIP | `V_DASH1_CLIENTES_VIP` | Segmentador por nivel, clientes por nivel, boletos por rango de edad, gasto por nivel |
| D2 Dashboard Compras Proveedor | `V_DASH2_COMPRAS_PROVEEDOR` | Costo por proveedor, por categoría y por mes, unidades por categoría |

Para actualizar: los contenedores deben estar arriba; en Power BI, Inicio → Actualizar, con usuario `bi_cine` / `Bi12345`.

---

## 7. Cómo levantar el proyecto desde cero

1. Requisitos: Docker Desktop y **al menos 20 GB libres** en disco (la imagen del gateway ocupa unos 5 GB comprimida).
2. `docker compose up -d --build`
3. Una sola vez: `powershell -File .\02_oltp_citus\00_preparar_nodos.ps1` (crea la base en los 3 nodos y registra los workers).
4. Ejecutar los DDL en este orden: `01_oltp_oracle` → `02_oltp_citus/01_ddl_citus.sql` → `03_oltp_mongo` → `04_procedimientos`.
5. Cargar los datos: `cd 05_datos; pip install -r requirements.txt; python generador.py`.
6. Ejecutar el DWH: `06_dwh/01..07` (como SYSTEM en el puerto 1522; el link Oracle se crea con `sp_crear_link`).
7. DB Link a Postgres: `08_dblink_postgres/paso1_gateway.ps1`, luego `paso2_etl.ps1` y `paso3_prueba.ps1`.
7b. DB Link a Mongo: `10_dblink_mongo/paso1_mongo_link.ps1` y luego `paso2_etl_y_prueba.ps1`.
8. Si la PC se reinicia: abrir Docker Desktop y ejecutar `docker compose up -d`. Los datos viven en volúmenes.

## 8. Cómo probar todo

```
powershell -ExecutionPolicy Bypass -File .\09_pruebas\probar_todo.ps1
```
El script revisa contenedores, conteos y procedimientos de las 3 bases OLTP, el extractor, los 2 gateways, el puente mongo_fdw, los 3 DB Links, las tablas externas de respaldo, los 15 ETL (todos deben terminar en EXITO), los objetos inválidos (deben ser 0), los jobs y las vistas BI con el usuario `bi_cine`. El resultado queda en `09_pruebas/resultado_pruebas.log`.

---

## 9. Decisiones técnicas y justificación (para la defensa)

1. **Citus en Docker:** un coordinador y 2 workers. Las tablas de ventas se distribuyen por `complejo_id` y están colocadas juntas, así que los JOIN de una orden con su detalle se resuelven en el mismo nodo.
2. **DB Link a Postgres con un gateway aparte:** la imagen Oracle Free 23ai no trae DG4ODBC (no tiene `hs/admin` ni el binario). Se usa un contenedor con Oracle Database Gateway for ODBC, que se licencia junto con Oracle Database sin costo extra (lo trae Oracle XE 18c, gratuito), más el driver libre psqlODBC. Es el esquema que recomienda Oracle: el gateway corre en un servidor separado de la base.
3. **Vistas intermedias en los dos lados:** las vistas `v_dwh_*` en Postgres entregan todo como `varchar`, y las vistas `SRC_*` en Oracle conservan los nombres de columna que esperan los ETL. Así se evitan los problemas de tipos del gateway (`LONG`, fechas con zona horaria) y los ETL no tuvieron que reescribirse.
4. **DB Link a Mongo con un puente `mongo_fdw`:** no hay un driver ODBC gratuito y vigente para MongoDB. El BI Connector solo es gratis para desarrollo y está siendo reemplazado por una opción de pago; los drivers comerciales (CData, Devart) cuestan entre 140 y 650 USD al año. La solución gratuita es un Postgres 16 con la extensión `mongo_fdw` (paquete oficial de apt.postgresql.org), que presenta las colecciones como tablas foráneas. Oracle llega a ese Postgres con el mismo gateway DG4ODBC que usa para Citus, así que la consulta va en vivo: Oracle → gateway → Postgres → Mongo. El `extractor` con CSV y tablas externas queda como respaldo.
5. **Vistas tipadas para Power BI:** se castean los NUMBER para que Power BI los trate como números.

## 10. Problemas encontrados y cómo se resolvieron

| Problema | Solución |
|---|---|
| Oracle Free no incluye DG4ODBC | Gateway en un contenedor aparte (`gateway-pg`) |
| Citus 12 no propaga `CREATE DATABASE` | `00_preparar_nodos.ps1` la crea en cada nodo |
| Las llaves duplicadas en Citus llegan como XX000 | Los manejadores capturan también `internal_error` |
| DBeaver falla con líneas `/` y líneas en blanco dentro de PL/SQL | Los scripts del DWH van sin `/`; las versiones para sqlplus agregan `/` automáticamente |
| Power BI leía los NUMBER como texto | Vistas con `CAST(... AS NUMBER(p,s))` |
| Disco C lleno al descargar el gateway: Docker se cayó | Liberar espacio (se recomiendan más de 20 GB), `wsl --shutdown` y reiniciar Docker. Los datos no se perdieron |
| El link `LNK_PG` es privado de `dwh_cine` | Se consulta como `dwh_cine` o mediante las vistas `SRC_*` |
| No hay driver ODBC libre para MongoDB | Puente Postgres + `mongo_fdw` y un segundo gateway (`gateway-mongo`) → DB Link `LNK_MONGO` |
| Docker apagado tras reiniciar la PC (`failed to connect to the docker API`) | Abrir Docker Desktop, esperar *Engine running* y ejecutar `docker compose up -d` |
| Citus no planifica funciones `LANGUAGE sql` con parámetros ("could not create distributed plan") | `sp_cliente_consultar`, `sp_orden_boletos_consultar` y `sp_venta_dulceria_consultar` se reescribieron en PL/pgSQL con `RETURN QUERY` |

## 11. Estructura de carpetas

```
proyecto-abd/
├─ docker-compose.yml          servicios (incluye gateway-pg, mongo-fdw y gateway-mongo)
├─ 01_oltp_oracle/             usuario y DDL del OLTP Oracle
├─ 02_oltp_citus/              preparación de nodos y DDL distribuido
├─ 03_oltp_mongo/              colecciones con validadores
├─ 04_procedimientos/          procedimientos de los 5 formularios
├─ 05_datos/                   generador de datos (Python)
├─ 06_dwh/                     DDL, links, tablas externas, ETL, jobs, vistas BI
├─ 07_extractor/               servicio Mongo/Postgres -> CSV
├─ 08_dblink_postgres/         gateway + DB Link a Postgres (pasos 1-3)
├─ 09_pruebas/                 prueba integral (probar_todo.ps1)
├─ 10_dblink_mongo/            puente mongo_fdw + DB Link a Mongo (pasos 1-2)
├─ intercambio/                CSV generados (staging)
├─ docs/                       diagramas OLTP y DWH (Mermaid)
├─ Reportes_DWH_Cine.pbix      5 reportes + 2 dashboards
└─ CONTEXTO_PROYECTO.md        este documento
```

## 12. Resultado de las pruebas (6 y 10 de diciembre de 2026)

Ejecutada con `09_pruebas/probar_todo.ps1`. Todo pasó.

| Componente | Resultado |
|---|---|
| Contenedores | 8 de 8 en ejecución (Citus en estado *healthy*) |
| Oracle OLTP | complejos 8, salas 58, películas 120, funciones 15 000, empleados 120, proveedores 15, productos 40, compras 12 000, inventario 320. 0 objetos inválidos, 8 procedimientos válidos |
| Citus | 2 workers activos; 6 tablas distribuidas (8 shards) y 4 de referencia. Clientes 12 000, membresías 3 000, órdenes de taquilla 20 000, boletos 48 874, órdenes de dulcería 18 000, detalles 44 811. 11 procedimientos y funciones; consultas probadas |
| MongoDB | reseñas 15 000, encuestas 12 000, cupones 40; 3 validadores |
| DB Link Oracle → Oracle | `funciones@lnk_oltp_oracle` = 15 000 |
| DB Link Oracle → Postgres | `SRC_CLIENTES` = 12 000, `SRC_TAQUILLA` = 48 874 (vía gateway DG4ODBC) |
| DB Link Oracle → MongoDB | `SRC_RESENAS` = 15 000 y `SRC_PROMOCIONES` = 40 (vía `gateway-mongo` y `mongo_fdw`); prueba del 10 de diciembre |
| Carga incremental desde Mongo | se insertó la reseña 15001 en Mongo y el ETL la trajo por `LNK_MONGO` (1 fila; el total pasó a 15 001) |
| Tablas externas (respaldo) | `EXT_RESENAS` = 15 000, `EXT_PROMOCIONES` = 40 |
| 15 ETL | 15 de 15 en EXITO, 0 errores, 0 objetos inválidos en el DWH |
| Carga incremental por DB Link | se modificó la orden 1 en Postgres y el ETL trajo sus 3 boletos; la marca de agua avanzó |
| Jobs | `JOB_ETL_DIMENSIONES` y `JOB_ETL_HECHOS` activos, 0 fallos |
| DWH | dim_tiempo 1 827, dim_cliente 12 001, dim_membresia 3 001 (incluyen la fila 0); fact_venta_taquilla 48 874, fact_venta_dulceria 44 811, fact_ocupacion_funcion 14 835, fact_compras_inventario 12 000, fact_experiencia_resenas 15 000 (15 001 tras la prueba del 10 de diciembre) |
| Vistas BI (usuario `bi_cine`) | RPT1 105, RPT2 256, RPT3 868, RPT4 40, RPT5 7 256, DASH1 21, DASH2 224 filas |
| Power BI | las 7 páginas se actualizan contra el DWH sin errores |

Los conteos de los hechos cuadran con el origen: 48 874 boletos en Postgres equivalen a 48 874 filas en `FACT_VENTA_TAQUILLA`, y 44 811 detalles de dulcería a 44 811 filas en `FACT_VENTA_DULCERIA`. `FACT_OCUPACION_FUNCION` tiene menos filas que funciones porque solo carga funciones hasta mañana y con sala y película válidas.
