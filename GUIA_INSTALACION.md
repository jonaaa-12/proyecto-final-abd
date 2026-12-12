# Guía de instalación y prueba: Proyecto Final ABD

Esta guía sirve para levantar el proyecto completo en otra PC con Windows, desde cero, y comprobar que todo funciona. La instalación está automatizada: son unos pocos comandos y luego hay que esperar.

Repositorio: https://github.com/jonaaa-12/proyecto-final-abd

---

## 1. Requisitos

| Requisito | Detalle |
|---|---|
| Windows 10 u 11 | Con PowerShell (viene incluido) |
| Docker Desktop | https://www.docker.com/products/docker-desktop/ (requiere WSL 2; el instalador lo ofrece) |
| Git | `winget install --id Git.Git -e` o https://git-scm.com |
| Espacio en disco | **Al menos 25 GB libres** en C:. Con menos, Docker puede caerse a mitad de la descarga |
| RAM | 8 GB mínimo (16 GB recomendado): son 10 contenedores, dos de ellos Oracle |
| Internet | La primera vez se descargan unos 10 GB de imágenes |
| Power BI Desktop | Opcional, solo para abrir los reportes (Microsoft Store) |

No hace falta instalar Oracle, Postgres, Mongo ni Python en la PC: todo corre dentro de Docker.

---

## 2. Instalación

### Paso 1: abrir Docker Desktop
Ábrelo y espera a que abajo a la izquierda diga **Engine running**.

### Paso 2: descargar el proyecto
En PowerShell:
```powershell
cd $HOME
git clone https://github.com/jonaaa-12/proyecto-final-abd.git
cd proyecto-final-abd
```

### Paso 3: instalar todo
```powershell
powershell -ExecutionPolicy Bypass -File .\11_instalacion\instalar_todo.ps1
```

Este script hace todo en orden y muestra en cada paso qué está haciendo:

1. Revisa que Docker esté encendido y que haya espacio libre.
2. Descarga las imágenes y levanta los 10 contenedores. La imagen del gateway ODBC pesa unos 5 GB, así que la primera vez es lo que más tarda.
3. Espera a que arranquen las bases. Cada Oracle tarda de 1 a 3 minutos.
4. Crea la base distribuida en Citus (coordinador y 2 workers) con sus tablas y procedimientos.
5. Crea el usuario, las tablas y los procedimientos del OLTP Oracle.
6. Crea las colecciones de MongoDB con sus validadores.
7. Carga los datos de prueba en las 3 bases, más de 10 000 registros por base. Tarda de 5 a 15 minutos.
8. Crea el Data Warehouse: tablas, los 3 DB Links, los 15 ETL, los jobs y las vistas de BI.
9. Ejecuta la primera carga del DWH.
10. Corre la prueba integral.

**Duración total:** entre 20 y 60 minutos, según el internet y la PC. Todo queda registrado en `11_instalacion\instalacion.log`.

> Las letras rojas que salen durante la descarga de Docker son normales: son mensajes de progreso. Solo importa si el script se detiene con un mensaje de error.

---

## 3. Pruebas

### Prueba integral (corre sola al final de la instalación)
Para repetirla:
```powershell
powershell -ExecutionPolicy Bypass -File .\09_pruebas\probar_todo.ps1
```
Revisa contenedores, conteos de las 3 bases, los 3 DB Links, los 15 ETL, los jobs y las vistas de BI. El resultado queda en `09_pruebas\resultado_pruebas.log`.

### Batería de pruebas funcionales (62 pruebas)
```powershell
powershell -ExecutionPolicy Bypass -File .\09_pruebas\probar_ingeniero.ps1
```
Prueba los 5 formularios con casos válidos y casos que deben fallar. También sigue los datos nuevos desde las 3 bases hasta el DWH, concilia el origen contra el DWH, comprueba que repetir los ETL no duplica datos, ejecuta los jobs y revisa los permisos del usuario de BI. Al final debe decir **62 pruebas OK, 0 FALLAS**. El resultado queda en `09_pruebas\resultado_ingeniero.log`.

> Esta batería deja registros de prueba marcados como "QA" en las bases (una película, un cliente, unas ventas y una reseña). Es normal.

### Qué debe salir

| Componente | Valor esperado (instalación limpia) |
|---|---|
| Oracle OLTP | 15 000 funciones, 12 000 compras, 120 películas |
| Citus | 12 000 clientes, 3 000 membresías, unos 48 800 boletos, unas 44 800 líneas de dulcería |
| MongoDB | 15 000 reseñas, 12 000 encuestas, 40 cupones |
| DB Links | `LNK_OLTP_ORACLE`, `LNK_PG` y `LNK_MONGO` devuelven datos |
| ETL | 15 de 15 en EXITO, 0 objetos inválidos |
| Jobs | `JOB_ETL_DIMENSIONES` y `JOB_ETL_HECHOS` activos |

---

## 4. Conectarse a las bases (DBeaver, SQL Developer, etc.)

| Base | Host:puerto | Servicio / base | Usuario / clave |
|---|---|---|---|
| OLTP Oracle | localhost:1523 | FREEPDB1 | `cine_oltp` / `Cine123` |
| DWH Oracle | localhost:1522 | FREEPDB1 | `dwh_cine` / `Dwh12345` |
| DWH (solo lectura BI) | localhost:1522 | FREEPDB1 | `bi_cine` / `Bi12345` |
| Postgres + Citus | localhost:5432 | oltp_cine_taquilla | `postgres` / `postgres` |
| MongoDB | localhost:27017 | oltp_cine_experiencia | sin autenticación |

Administrador de los Oracle: `SYSTEM` / `Oracle123`. Son claves de prueba, solo para este entorno local.

Consultas útiles en el DWH (como `dwh_cine`):
```sql
SELECT db_link, host FROM user_db_links;                    -- los 3 DB Links
SELECT COUNT(*) FROM src_clientes;                           -- Postgres por LNK_PG
SELECT COUNT(*) FROM src_resenas;                            -- Mongo por LNK_MONGO
SELECT COUNT(*) FROM funciones@lnk_oltp_oracle;              -- Oracle por LNK_OLTP_ORACLE
SELECT proceso, estado, filas, inicio FROM etl_log ORDER BY log_id DESC FETCH FIRST 15 ROWS ONLY;
SELECT job_name, state, run_count, failure_count FROM user_scheduler_jobs;
```

---

## 5. Power BI

1. Abre `Reportes_DWH_Cine.pbix`.
2. Si pide credenciales de Oracle: elige **Base de datos**, usuario `bi_cine` y clave `Bi12345`.
3. Haz clic en **Inicio → Actualizar**.

El reporte tiene 7 páginas: 5 reportes (R1 a R5) y 2 dashboards (D1 y D2). Si Power BI dice que no encuentra el proveedor de Oracle, instala **Oracle Client for Microsoft Tools** (ODAC) desde la web de Oracle.

---

## 6. Uso diario

| Acción | Comando (desde la carpeta del proyecto) |
|---|---|
| Encender después de reiniciar la PC | Abrir Docker Desktop y ejecutar `docker compose up -d` |
| Ver el estado | `docker compose ps` |
| Apagar sin perder datos | `docker compose stop` |
| **Borrar todo** (contenedores y datos) | `docker compose down -v` |
| Reinstalar desde cero | `docker compose down -v` y luego `instalar_todo.ps1` |

---

## 7. Problemas frecuentes

| Problema | Solución |
|---|---|
| `failed to connect to the docker API` | Docker Desktop está apagado. Ábrelo, espera *Engine running* y repite |
| Se queda mucho tiempo en "Extracting" o Docker deja de responder (`500 Internal Server Error`) | Casi siempre es falta de espacio en disco. Libera espacio, cierra Docker Desktop, ejecuta `wsl --shutdown`, ábrelo de nuevo y repite la instalación |
| `port is already allocated` | Otro programa usa el puerto 1522, 1523, 5432 o 27017 (por ejemplo, un Postgres u Oracle instalado en la PC). Detén ese servicio y repite |
| El script se queda en "Esperando a Oracle" | La primera vez puede tardar hasta 5 minutos. Si nunca termina, revisa `docker compose logs oracle-dwh` |
| Error al cargar datos: "ya tiene datos" | Ya se habían cargado antes. Para reinstalar limpio: `docker compose down -v` y vuelve a ejecutar el instalador |
| Al pegar un comando largo se parte en dos líneas | Pégalo completo en una sola línea |
| Power BI: `ORA-50201` o no conecta | Los contenedores están apagados: `docker compose up -d` y espera 2 minutos |

---

## 8. Más información

- `CONTEXTO_PROYECTO.md`: arquitectura, decisiones técnicas, modelo del DWH y resultados de las pruebas.
- `docs/`: diagramas de las bases OLTP y del DWH.
- `README.md`: resumen rápido.
