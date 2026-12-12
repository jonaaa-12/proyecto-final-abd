# Mini Data Warehouse - Cadena de cines


> Documentación completa del proyecto (arquitectura, decisiones, pruebas): **CONTEXTO_PROYECTO.md**
## Levantar
**Instalacion automatica desde cero:** `powershell -ExecutionPolicy Bypass -File .\11_instalacion\instalar_todo.ps1` (requiere Docker Desktop y ~25 GB libres).

Pasos manuales:
1. `docker compose up -d --build` (Oracle OLTP:1523, Oracle DWH:1522, Citus:5432, Mongo:27017, extractor, gateway-pg y gateway-mongo para los DB Links, mongo-fdw como puente a Mongo)
2. Una sola vez: `02_oltp_citus/00_preparar_nodos.ps1`.
3. Datos: `cd 05_datos; pip install -r requirements.txt; python generador.py` (`--limpiar` para recargar).
4. Scripts SQL en orden: 01_oltp_oracle -> 02_oltp_citus -> 03_oltp_mongo -> 04_procedimientos -> 06_dwh (01..06).

## Conexiones
| Base | Host:puerto | Usuario / clave |
|---|---|---|
| OLTP Oracle | localhost:1523/FREEPDB1 | cine_oltp / Cine123 |
| DWH Oracle | localhost:1522/FREEPDB1 | dwh_cine / Dwh12345 (lectura BI: bi_cine / Bi12345) |
| Citus | localhost:5432/oltp_cine_taquilla | postgres / postgres |
| Mongo | localhost:27017/oltp_cine_experiencia | sin autenticacion |

## Power BI
Conectar a DWH Oracle con `bi_cine` y usar las vistas `DWH_CINE.V_RPT1..5` y `V_DASH1..2`.


## DB Link Oracle -> Postgres (DG4ODBC)
Scripts en `08_dblink_postgres/` (ejecutar desde la raiz del proyecto con PowerShell):
1. `paso1_gateway.ps1`: levanta `gateway-pg`, crea vistas `v_dwh_*` en Postgres y el link `LNK_PG` + vistas `SRC_*` en el DWH.
2. `paso2_etl.ps1`: recompila los 15 ETL (leen Postgres por `@lnk_pg`) y los ejecuta.
3. `paso3_prueba.ps1`: prueba de carga incremental (modifica una orden en Postgres y la trae al DWH).
La imagen `pachot/yora-gateway` pesa ~5 GB: asegurar al menos 20 GB libres en disco antes de descargarla.

## DB Link Oracle -> MongoDB (DG4ODBC + mongo_fdw)
Scripts en `10_dblink_mongo/`:
1. `paso1_mongo_link.ps1`: construye `mongo-fdw` (Postgres 16 + mongo_fdw), levanta `gateway-mongo` y crea `LNK_MONGO` + vistas `SRC_RESENAS`, `SRC_PROMOCIONES`.
2. `paso2_etl_y_prueba.ps1`: recompila los 15 ETL (todo por DB Link), los ejecuta e inserta una resena en Mongo para probar la carga incremental.
