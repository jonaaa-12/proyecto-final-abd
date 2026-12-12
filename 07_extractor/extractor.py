"""Extractor: exporta Postgres/Citus y Mongo a CSV en /intercambio (sustituye al DG4ODBC,
que no viene en la imagen oracle-free). Oracle DWH lee los CSV con tablas externas.
Se repite cada INTERVALO_SEG segundos; usar --once para una sola pasada."""
import csv, os, sys, time, traceback
import psycopg2
from pymongo import MongoClient

OUT = os.getenv("OUT_DIR", "/intercambio")
PG = dict(host=os.getenv("PG_HOST", "citus-coordinator"), port=int(os.getenv("PG_PORT", "5432")),
          dbname=os.getenv("PG_DB", "oltp_cine_taquilla"), user="postgres", password="postgres")
MONGO_URI = os.getenv("MONGO_URI", "mongodb://mongo:27017")
FMT = "YYYY-MM-DD HH24:MI:SS"

PG_QUERIES = {
  "clientes.csv": "SELECT cliente_id, complejo_id, nombre, email, genero, fecha_nacimiento, "
                  f"to_char(fecha_registro, '{FMT}') FROM clientes",
  "membresias.csv": "SELECT membresia_id, complejo_id, cliente_id, nivel, puntos_acumulados, fecha_inicio, estado FROM membresias_vip",
  "taquilla_boletos.csv": "SELECT b.complejo_id, b.boleto_id, b.orden_taquilla_id, b.funcion_id, b.tipo_entrada, "
      "b.precio_unitario, b.activo, o.cliente_id, o.canal_venta, o.metodo_pago, "
      f"to_char(o.fecha_compra, '{FMT}'), o.estado, to_char(o.fecha_modificacion, '{FMT}'), "
      "round(b.precio_unitario * 0.15, 2) "
      "FROM detalle_boletos b JOIN ordenes_taquilla o ON o.complejo_id = b.complejo_id AND o.orden_taquilla_id = b.orden_taquilla_id",
  "dulceria_detalle.csv": "SELECT d.complejo_id, d.detalle_id, d.orden_dulceria_id, d.producto_id, d.cantidad, d.precio_unitario, "
      f"d.subtotal, o.cliente_id, o.canal_venta, o.metodo_pago, to_char(o.fecha_compra, '{FMT}'), o.estado, "
      f"to_char(o.fecha_modificacion, '{FMT}') "
      "FROM detalle_dulceria d JOIN ordenes_dulceria o ON o.complejo_id = d.complejo_id AND o.orden_dulceria_id = d.orden_dulceria_id",
  "ocupacion.csv": "SELECT funcion_id, count(*) FILTER (WHERE activo), COALESCE(sum(precio_unitario) FILTER (WHERE activo), 0) "
      "FROM detalle_boletos GROUP BY funcion_id",
}

def escribir(nombre, filas):
    tmp = os.path.join(OUT, nombre + ".tmp")
    with open(tmp, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, quoting=csv.QUOTE_ALL)
        n = 0
        for fila in filas:
            w.writerow(["" if v is None else v for v in fila]); n += 1
    os.replace(tmp, os.path.join(OUT, nombre))
    return n

def f(d):
    return d.strftime("%Y-%m-%d %H:%M:%S") if d else ""

def pasada():
    con = psycopg2.connect(**PG); con.set_session(readonly=True)
    cur = con.cursor(); cur.execute("SET TIME ZONE 'UTC'")
    for nombre, q in PG_QUERIES.items():
        cur.execute(q)
        print(f"  {nombre}: {escribir(nombre, cur)} filas", flush=True)
    con.close()
    db = MongoClient(MONGO_URI)["oltp_cine_experiencia"]
    res = ((r["resena_id"], r["pelicula_id"], r["complejo_id"], r["cliente_id"], r["calificacion_1_5"],
            len(r.get("tags", [])), len(r.get("comentario", "")), f(r["fecha_resena"]))
           for r in db.resenas_peliculas.find().sort("resena_id", 1))
    print(f"  resenas.csv: {escribir('resenas.csv', res)} filas", flush=True)
    pro = ((c["cupon_id"], c["codigo"], c["tipo_descuento"], c["valor_descuento"], c["aplica_a"],
            f(c["fecha_inicio"]), f(c["fecha_fin"]), 1 if c["activo"] else 0)
           for c in db.promociones_cupones.find().sort("cupon_id", 1))
    print(f"  promociones.csv: {escribir('promociones.csv', pro)} filas", flush=True)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    intervalo = int(os.getenv("INTERVALO_SEG", "120"))
    while True:
        try:
            print(time.strftime("%H:%M:%S"), "exportando...", flush=True); pasada()
        except Exception:
            traceback.print_exc()
        if "--once" in sys.argv: break
        time.sleep(intervalo)
