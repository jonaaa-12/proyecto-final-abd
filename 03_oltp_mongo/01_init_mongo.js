// =====================================================================
// oltp_cine_experiencia (MongoDB)
// Ejecutar:  mongosh "mongodb://localhost:27017" 01_init_mongo.js
// =====================================================================
const dbx = db.getSiblingDB("oltp_cine_experiencia");

dbx.createCollection("resenas_peliculas", {
  validator: { $jsonSchema: {
    bsonType: "object",
    required: ["resena_id","pelicula_id","complejo_id","cliente_id","calificacion_1_5","fecha_resena"],
    properties: {
      resena_id:        { bsonType: ["int","long"] },
      pelicula_id:      { bsonType: ["int","long"] },
      complejo_id:      { bsonType: ["int","long"] },
      cliente_id:       { bsonType: ["int","long"] },
      calificacion_1_5: { bsonType: "int", minimum: 1, maximum: 5 },
      comentario:       { bsonType: "string" },
      tags:             { bsonType: "array", items: { bsonType: "string" } },
      fecha_resena:     { bsonType: "date" }
    }
  }}
});

dbx.createCollection("encuestas_sala", {
  validator: { $jsonSchema: {
    bsonType: "object",
    required: ["encuesta_id","complejo_id","sala_id","cliente_id","limpieza_score","audio_score","atencion_score","fecha_encuesta"],
    properties: {
      encuesta_id:    { bsonType: ["int","long"] },
      complejo_id:    { bsonType: ["int","long"] },
      sala_id:        { bsonType: ["int","long"] },
      cliente_id:     { bsonType: ["int","long"] },
      limpieza_score: { bsonType: "int", minimum: 1, maximum: 5 },
      audio_score:    { bsonType: "int", minimum: 1, maximum: 5 },
      atencion_score: { bsonType: "int", minimum: 1, maximum: 5 },
      comentarios_extra: { bsonType: "object" },
      fecha_encuesta: { bsonType: "date" }
    }
  }}
});

dbx.createCollection("promociones_cupones", {
  validator: { $jsonSchema: {
    bsonType: "object",
    required: ["cupon_id","codigo","tipo_descuento","valor_descuento","aplica_a","fecha_inicio","fecha_fin","activo"],
    properties: {
      cupon_id:        { bsonType: ["int","long"] },
      codigo:          { bsonType: "string" },
      tipo_descuento:  { enum: ["PORCENTAJE","MONTO_FIJO"] },
      valor_descuento: { bsonType: ["int","long","double","decimal"], minimum: 0 },
      aplica_a:        { enum: ["Taquilla","Dulceria"] },
      fecha_inicio:    { bsonType: "date" },
      fecha_fin:       { bsonType: "date" },
      activo:          { bsonType: "bool" }
    }
  }}
});

dbx.resenas_peliculas.createIndex({ resena_id: 1 }, { unique: true });
dbx.resenas_peliculas.createIndex({ pelicula_id: 1, fecha_resena: -1 });
dbx.resenas_peliculas.createIndex({ complejo_id: 1 });
dbx.encuestas_sala.createIndex({ encuesta_id: 1 }, { unique: true });
dbx.encuestas_sala.createIndex({ complejo_id: 1, sala_id: 1, fecha_encuesta: -1 });
dbx.promociones_cupones.createIndex({ cupon_id: 1 }, { unique: true });
dbx.promociones_cupones.createIndex({ codigo: 1 }, { unique: true });

print("Colecciones listas: " + dbx.getCollectionNames().join(", "));
