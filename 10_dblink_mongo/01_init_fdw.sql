-- Se ejecuta una sola vez al crear el contenedor mongo-fdw (base mongo_bridge).
CREATE EXTENSION IF NOT EXISTS mongo_fdw;
CREATE SERVER mongo_srv FOREIGN DATA WRAPPER mongo_fdw OPTIONS (address 'mongo', port '27017');
CREATE USER MAPPING FOR PUBLIC SERVER mongo_srv;

CREATE FOREIGN TABLE f_resenas_peliculas (
  _id name, resena_id bigint, pelicula_id bigint, complejo_id bigint, cliente_id bigint,
  calificacion_1_5 int, comentario text, tags json, fecha_resena timestamp
) SERVER mongo_srv OPTIONS (database 'oltp_cine_experiencia', collection 'resenas_peliculas');

CREATE FOREIGN TABLE f_promociones_cupones (
  _id name, cupon_id bigint, codigo text, tipo_descuento text, valor_descuento float8,
  aplica_a text, fecha_inicio timestamp, fecha_fin timestamp, activo boolean
) SERVER mongo_srv OPTIONS (database 'oltp_cine_experiencia', collection 'promociones_cupones');

CREATE FOREIGN TABLE f_encuestas_sala (
  _id name, encuesta_id bigint, complejo_id bigint, sala_id bigint, cliente_id bigint,
  limpieza_score int, audio_score int, atencion_score int, fecha_encuesta timestamp
) SERVER mongo_srv OPTIONS (database 'oltp_cine_experiencia', collection 'encuestas_sala');

-- Vistas planas (todo varchar) con las mismas columnas que usaba el CSV, para el DB Link.
CREATE VIEW v_dwh_resenas AS
SELECT resena_id::varchar(30) AS resena_id, pelicula_id::varchar(30) AS pelicula_id,
       complejo_id::varchar(30) AS complejo_id, cliente_id::varchar(30) AS cliente_id,
       calificacion_1_5::varchar(10) AS calificacion,
       COALESCE(json_array_length(tags), 0)::varchar(10) AS num_tags,
       length(COALESCE(comentario, ''))::varchar(10) AS longitud,
       to_char(fecha_resena, 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha
FROM f_resenas_peliculas;

CREATE VIEW v_dwh_promociones AS
SELECT cupon_id::varchar(30) AS cupon_id, codigo::varchar(40) AS codigo, tipo_descuento::varchar(20) AS tipo,
       valor_descuento::varchar(30) AS valor, aplica_a::varchar(20) AS aplica_a,
       to_char(fecha_inicio, 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_inicio,
       to_char(fecha_fin, 'YYYY-MM-DD HH24:MI:SS')::varchar(30) AS fecha_fin,
       (CASE WHEN activo THEN '1' ELSE '0' END)::varchar(5) AS activo
FROM f_promociones_cupones;
