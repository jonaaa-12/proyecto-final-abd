print("===== T3 MONGO: conteos =====");
const d = db.getSiblingDB("oltp_cine_experiencia");
["resenas_peliculas","encuestas_sala","promociones_cupones"].forEach(c => print(c + ": " + d.getCollection(c).countDocuments()));
print("validadores: " + d.getCollectionInfos().filter(c => c.options && c.options.validator).length);
