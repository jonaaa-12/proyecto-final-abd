# Postgres 16 con mongo_fdw: expone las colecciones de MongoDB como tablas foraneas.
# Oracle DWH llega aqui por DB Link (gateway-mongo / DG4ODBC).
FROM postgres:16-trixie
RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-16-mongo-fdw \
 && rm -rf /var/lib/apt/lists/*
COPY 01_init_fdw.sql /docker-entrypoint-initdb.d/01_init_fdw.sql
