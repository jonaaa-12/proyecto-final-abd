// Pruebas de MongoDB. Recibe las variables peli, cli (definidas antes por el script).
const d = db.getSiblingDB("oltp_cine_experiencia");
print("===== MONGO: validadores $jsonSchema =====");
try {
  d.resenas_peliculas.insertOne({resena_id: 999999, pelicula_id: 1, complejo_id: 1, cliente_id: 1, calificacion_1_5: 9, fecha_resena: new Date()});
  print("[FALLA] acepto calificacion 9");
} catch (e) { print("[OK]    resena con calificacion 9 rechazada por el validador"); }
try {
  d.promociones_cupones.insertOne({cupon_id: 999999, codigo: "X"});
  print("[FALLA] acepto cupon incompleto");
} catch (e) { print("[OK]    cupon sin campos obligatorios rechazado por el validador"); }
print("===== MONGO: resena nueva para la pelicula QA =====");
const rid = d.resenas_peliculas.find().sort({resena_id: -1}).limit(1).toArray()[0].resena_id + 1;
d.resenas_peliculas.insertOne({resena_id: rid, pelicula_id: peli, complejo_id: 1, cliente_id: cli, calificacion_1_5: 4,
  comentario: "Resena de prueba del ingeniero", tags: ["qa", "prueba", "dblink"], fecha_resena: new Date()});
print("[OK]    resena insertada id=" + rid);
print("QA_RESENA=" + rid);
