# DWH_CINE - esquema constelacion (5 hechos, 10 dimensiones + tiempo)

```mermaid
erDiagram
  DIM_TIEMPO ||--o{ FACT_VENTA_TAQUILLA : tiempo_key
  DIM_TIEMPO ||--o{ FACT_VENTA_DULCERIA : tiempo_key
  DIM_TIEMPO ||--o{ FACT_OCUPACION_FUNCION : tiempo_key
  DIM_TIEMPO ||--o{ FACT_COMPRAS_INVENTARIO : tiempo_key
  DIM_TIEMPO ||--o{ FACT_EXPERIENCIA_RESENAS : tiempo_key
  DIM_COMPLEJO ||--o{ FACT_VENTA_TAQUILLA : complejo_key
  DIM_COMPLEJO ||--o{ FACT_VENTA_DULCERIA : complejo_key
  DIM_COMPLEJO ||--o{ FACT_OCUPACION_FUNCION : complejo_key
  DIM_COMPLEJO ||--o{ FACT_COMPRAS_INVENTARIO : complejo_key
  DIM_COMPLEJO ||--o{ FACT_EXPERIENCIA_RESENAS : complejo_key
  DIM_SALA ||--o{ FACT_VENTA_TAQUILLA : sala_key
  DIM_SALA ||--o{ FACT_OCUPACION_FUNCION : sala_key
  DIM_PELICULA ||--o{ FACT_VENTA_TAQUILLA : pelicula_key
  DIM_PELICULA ||--o{ FACT_OCUPACION_FUNCION : pelicula_key
  DIM_PELICULA ||--o{ FACT_EXPERIENCIA_RESENAS : pelicula_key
  DIM_DISTRIBUIDORA ||--o{ DIM_PELICULA : distribuidora_id
  DIM_CLIENTE ||--o{ FACT_VENTA_TAQUILLA : cliente_key
  DIM_CLIENTE ||--o{ FACT_VENTA_DULCERIA : cliente_key
  DIM_CLIENTE ||--o{ FACT_EXPERIENCIA_RESENAS : cliente_key
  DIM_MEMBRESIA ||--o{ FACT_VENTA_TAQUILLA : membresia_key
  DIM_MEMBRESIA ||--o{ FACT_VENTA_DULCERIA : membresia_key
  DIM_PRODUCTO_DULCERIA ||--o{ FACT_VENTA_DULCERIA : producto_key
  DIM_PRODUCTO_DULCERIA ||--o{ FACT_COMPRAS_INVENTARIO : producto_key
  DIM_PROVEEDOR ||--o{ FACT_COMPRAS_INVENTARIO : proveedor_key
  DIM_EMPLEADO ||--o{ FACT_COMPRAS_INVENTARIO : empleado_key
  DIM_PROMOCION { number promocion_key PK }
```

DIM_PROMOCION (Mongo) se carga con su ETL; las ventas aun no guardan el cupon usado, por eso no tiene FK en los hechos.

## Flujo de datos
- Oracle OLTP -> DWH: **DB Link** `LNK_OLTP_ORACLE` (homogeneo).
- Postgres/Citus -> DWH: **DB Link heterogeneo** `LNK_PG` a traves de Oracle Database Gateway for ODBC (DG4ODBC, contenedor `gateway-pg`, puerto 1520, SID `YORA`) + driver psqlODBC. En Postgres hay vistas `v_dwh_*` y en el DWH vistas `SRC_*` que las leen por `@lnk_pg`; los ETL de clientes, membresias, taquilla, dulceria y ocupacion leen `SRC_*`.
- Mongo -> DWH: **DB Link heterogeneo** `LNK_MONGO`: Oracle -> `gateway-mongo` (DG4ODBC) -> Postgres `mongo-fdw` (extension `mongo_fdw`, base `mongo_bridge`) -> MongoDB. En el DWH, vistas `SRC_RESENAS` y `SRC_PROMOCIONES`. El `extractor` + tablas externas `EXT_*` quedan como respaldo.
- 15 ETL (10 volatiles con MERGE + 5 incrementales con `ETL_WATERMARK`), bitacora en `ETL_LOG`.
- Oracle Jobs: `JOB_ETL_DIMENSIONES` (30 min) y `JOB_ETL_HECHOS` (10 min).
