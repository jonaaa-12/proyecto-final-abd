#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Generador de datos de prueba - Cadena de cines (Oracle + Postgres/Citus + Mongo)

Genera datos coherentes entre las tres bases (mismos complejo_id, sala_id,
pelicula_id, funcion_id, producto_id, cliente_id) con fechas de los ultimos
15 meses. Las tablas grandes superan los 10,000 registros.

Uso (desde 05_datos, con las bases arriba):
    python generador.py                 # carga las 3 bases (aborta si ya hay datos)
    python generador.py --limpiar       # borra los datos de prueba y vuelve a cargar
    python generador.py --solo-generar  # solo genera y valida en memoria, sin conectar

Conexiones (se pueden cambiar con variables de entorno):
    Oracle   cine_oltp / Cine123 @ localhost:1523/FREEPDB1
    Postgres postgres / postgres @ localhost:5432 / oltp_cine_taquilla
    Mongo    mongodb://localhost:27017 / oltp_cine_experiencia
"""
import argparse
import csv
import io
import math
import os
import random
import sys
from bisect import bisect_right
from collections import defaultdict
from datetime import datetime, timedelta, time as dtime

from faker import Faker

SEED = 2026
random.seed(SEED)
Faker.seed(SEED)
fake = Faker("es_MX")

ORACLE = dict(
    user=os.getenv("ORA_USER", "cine_oltp"),
    password=os.getenv("ORA_PASS", "Cine123"),
    dsn=os.getenv("ORA_DSN", "localhost:1523/FREEPDB1"),
)
PG = dict(
    host=os.getenv("PG_HOST", "localhost"),
    port=int(os.getenv("PG_PORT", "5432")),
    dbname=os.getenv("PG_DB", "oltp_cine_taquilla"),
    user=os.getenv("PG_USER", "postgres"),
    password=os.getenv("PG_PASS", "postgres"),
)
MONGO_URI = os.getenv("MONGO_URI", "mongodb://localhost:27017")
MONGO_DB = "oltp_cine_experiencia"

# Volumenes
N_FUNCIONES = 15000
N_EMPLEADOS = 120
N_PROVEEDORES = 15
N_COMPRAS = 12000
N_CLIENTES = 12000
N_MEMBRESIAS = 3000
N_ORD_TAQ = 20000
N_ORD_DUL = 18000
N_RESENAS = 15000
N_ENCUESTAS = 12000
N_CUPONES = 40

ISV = 0.15
LETRAS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
ASIENTOS_POR_FILA = 12

CIUDADES = [
    ("Tegucigalpa", "Francisco Morazán"), ("San Pedro Sula", "Cortés"),
    ("La Ceiba", "Atlántida"), ("Choluteca", "Choluteca"),
    ("Comayagua", "Comayagua"), ("El Progreso", "Yoro"),
    ("Danlí", "El Paraíso"), ("Siguatepeque", "Comayagua"),
]
GENEROS = ["Acción", "Comedia", "Drama", "Terror", "Animación", "Ciencia ficción",
           "Aventura", "Romance", "Suspenso", "Documental"]
CLASIFICACIONES = ["AA", "A", "B", "B15", "C"]
PUESTOS = ["Cajero", "Encargado de dulcería", "Proyeccionista", "Supervisor de sala",
           "Gerente de complejo", "Asistente administrativo"]
PRODUCTOS = [  # (nombre, categoria, costo)
    ("Palomitas pequeñas", "Snack", 9), ("Palomitas medianas", "Snack", 13),
    ("Palomitas grandes", "Snack", 18), ("Nachos con queso", "Snack", 22),
    ("Hot dog", "Snack", 20), ("Chocolates surtidos", "Snack", 12),
    ("Gomitas", "Snack", 8), ("Papas fritas", "Snack", 10),
    ("Pretzel", "Snack", 14), ("Churros", "Snack", 11),
    ("Nuggets", "Snack", 24), ("Helado de vainilla", "Snack", 15),
    ("Tostitos con salsa", "Snack", 13), ("Galletas", "Snack", 7),
    ("Mix de frutos secos", "Snack", 16),
    ("Refresco pequeño", "Bebida", 6), ("Refresco mediano", "Bebida", 8),
    ("Refresco grande", "Bebida", 10), ("Agua embotellada", "Bebida", 5),
    ("Jugo de naranja", "Bebida", 9), ("Café", "Bebida", 7),
    ("Té helado", "Bebida", 8), ("Cerveza artesanal", "Bebida", 25),
    ("Frappé", "Bebida", 20), ("Limonada", "Bebida", 8),
    ("Malteada", "Bebida", 22), ("Bebida energética", "Bebida", 14),
    ("Agua saborizada", "Bebida", 7),
    ("Combo individual", "Combo", 30), ("Combo pareja", "Combo", 52),
    ("Combo familiar", "Combo", 85), ("Combo niños", "Combo", 28),
    ("Combo nachos", "Combo", 38), ("Combo hot dog", "Combo", 32),
    ("Combo VIP", "Combo", 70), ("Combo amigos", "Combo", 66),
    ("Combo dulce", "Combo", 34), ("Combo snack", "Combo", 36),
    ("Combo estreno", "Combo", 58), ("Combo premium", "Combo", 76),
]
TAGS = ["actuacion", "guion", "efectos", "fotografia", "banda_sonora", "final",
        "ritmo", "humor", "sala_vip", "imax", "doblaje", "recomendada"]


def pesos(opciones, ws):
    return random.choices(opciones, weights=ws, k=1)[0]


def fecha_aleatoria(desde, hasta):
    seg = int((hasta - desde).total_seconds())
    return desde + timedelta(seconds=random.randint(0, max(seg, 1)))


def asientos_libres(usados_f, cap, n):
    filas = math.ceil(cap / ASIENTOS_POR_FILA)
    res, intentos = [], 0
    while len(res) < n and intentos < 300:
        intentos += 1
        s = (LETRAS[random.randrange(filas)], random.randint(1, ASIENTOS_POR_FILA))
        if s not in usados_f and s not in res:
            res.append(s)
    return res if len(res) == n else None


# ---------------------------------------------------------------------------
def generar():
    hoy = datetime.now().replace(minute=0, second=0, microsecond=0)
    inicio = hoy - timedelta(days=450)
    d = {}

    # ---- Oracle: catalogos ----
    complejos = []
    for i, (ciudad, region) in enumerate(CIUDADES, 1):
        apertura = datetime.combine(fake.date_between("-18y", "-4y"), dtime.min)
        complejos.append((i, f"CineMax {ciudad}", ciudad, region,
                          fake.street_address()[:190], apertura, 1))
    d["complejos"] = complejos

    tipos = ["2D", "2D", "2D", "3D", "VIP", "IMAX", "2D", "3D"]
    salas = []  # (sala_id, complejo_id, numero, tipo, capacidad)
    sid = 0
    for (cid, *_rest) in complejos:
        for num in range(1, random.randint(5, 8) + 1):
            sid += 1
            tipo = tipos[num - 1]
            cap = {"2D": random.randint(120, 180), "3D": random.randint(100, 150),
                   "IMAX": random.randint(200, 260), "VIP": random.randint(40, 60)}[tipo]
            salas.append((sid, cid, num, tipo, cap))
    d["salas"] = salas

    nombres_dist = ["Aurora Films", "Meridiano Pictures", "Faro Distribución", "Delta Cine",
                    "Orión Studios", "Cóndor Media", "Nébula Entertainment", "Pacífico Films"]
    paises = ["Estados Unidos", "México", "España", "Argentina", "Francia", "Reino Unido"]
    d["distribuidoras"] = [(i, n, random.choice(paises), round(random.uniform(15, 45), 2))
                           for i, n in enumerate(nombres_dist, 1)]

    peliculas = []
    for pid in range(1, 121):
        if pid <= 40:   # peliculas ya estrenadas antes del inicio del periodo
            estreno = inicio - timedelta(days=random.randint(0, 120))
        else:
            estreno = fecha_aleatoria(inicio, hoy - timedelta(days=5))
        estreno = datetime.combine(estreno.date(), dtime.min)
        titulo = fake.sentence(nb_words=3).rstrip(".").title()[:140]
        peliculas.append((pid, random.randint(1, len(nombres_dist)), titulo,
                          random.choice(GENEROS), random.choice(CLASIFICACIONES),
                          random.randint(85, 170), estreno))
    d["peliculas"] = peliculas
    peli_orden = sorted(peliculas, key=lambda p: p[6])
    estrenos = [p[6] for p in peli_orden]

    # ---- funciones (sin traslape: 4 horarios fijos por sala y dia) ----
    slots = [12, 15, 18, 21]
    base_precio = {"2D": 90, "3D": 120, "IMAX": 160, "VIP": 210}
    base_dia = hoy.replace(hour=0)
    combos = [(s, dia, h) for s in salas for dia in range(-450, 8) for h in slots]
    elegidos = random.sample(combos, N_FUNCIONES)
    elegidos.sort(key=lambda c: (c[1], c[2], c[0][0]))
    funciones, fun_info = [], {}
    for fid, (s, dia, h) in enumerate(elegidos, 1):
        fecha = (base_dia + timedelta(days=dia)).replace(hour=h)
        idx = bisect_right(estrenos, fecha)
        elig = peli_orden[max(0, idx - 25):idx]
        peli = random.choice(elig)
        precio = base_precio[s[3]] * (1.10 if fecha.weekday() >= 4 else 1.0)
        idioma = pesos(["Doblada", "Subtitulada", "Original"], [45, 45, 10])
        estado = "CANCELADA" if (fecha <= hoy and random.random() < 0.01) else "PROGRAMADA"
        funciones.append((fid, s[1], s[0], peli[0], fecha, round(precio, 2), idioma, estado))
        fun_info[fid] = dict(complejo=s[1], sala=s[0], tipo=s[3], cap=s[4],
                             fecha=fecha, precio=round(precio, 2), estado=estado)
    d["funciones"] = funciones

    # ---- empleados, proveedores, productos ----
    empleados = []
    for eid in range(1, N_EMPLEADOS + 1):
        cid = ((eid - 1) % len(complejos)) + 1 if eid <= len(complejos) * 3 else random.randint(1, len(complejos))
        ingreso = datetime.combine(fake.date_between("-10y", "-2m"), dtime.min)
        empleados.append((eid, cid, fake.name()[:95], random.choice(PUESTOS),
                          round(random.uniform(9000, 28000), 2), ingreso))
    d["empleados"] = empleados
    emp_por_complejo = defaultdict(list)
    for e in empleados:
        emp_por_complejo[e[1]].append(e[0])

    cats_prov = ["Snacks", "Bebidas", "Combos", "Empaques"]
    d["proveedores"] = [(i, fake.company()[:95], fake.name()[:95], random.choice(cats_prov))
                        for i in range(1, N_PROVEEDORES + 1)]

    productos = []
    for pid, (nombre, cat, costo) in enumerate(PRODUCTOS, 1):
        venta = round(costo * random.uniform(1.8, 2.6), 2)
        productos.append((pid, random.randint(1, N_PROVEEDORES), nombre, cat, float(costo), venta))
    d["productos"] = productos

    # ---- compras de inventario + existencias ----
    compras, acum = [], defaultdict(int)
    for cid_ in range(1, N_COMPRAS + 1):
        comp = random.randint(1, len(complejos))
        prod = random.choice(productos)
        cant = random.randint(20, 500)
        fecha = datetime.combine(fecha_aleatoria(inicio, hoy).date(), dtime.min)
        costo_total = round(cant * prod[4] * random.uniform(0.95, 1.05), 2)
        compras.append((cid_, comp, prod[1], prod[0], random.choice(emp_por_complejo[comp]),
                        fecha, cant, costo_total, "ACTIVA"))
        acum[(comp, prod[0])] += cant
    d["compras"] = compras
    d["inventario"] = [(c, p, int(q * 0.4)) for (c, p), q in sorted(acum.items())]

    # ---- Postgres: clientes y membresias ----
    clientes, cli_por_complejo = [], defaultdict(list)
    for cli_id in range(1, N_CLIENTES + 1):
        comp = random.randint(1, len(complejos))
        registro = fecha_aleatoria(inicio - timedelta(days=300), inicio + timedelta(days=30))
        clientes.append((cli_id, comp, fake.name()[:120], f"cliente{cli_id}@correo.hn",
                         pesos(["M", "F", "O"], [48, 48, 4]),
                         fake.date_between("-70y", "-14y"), registro))
        cli_por_complejo[comp].append((cli_id, registro))
    d["clientes"] = clientes

    membresias = []
    elegidos_m = random.sample(clientes, N_MEMBRESIAS)
    for mid, c in enumerate(elegidos_m, 1):
        ini = (c[6] + timedelta(days=random.randint(0, 120))).date()
        if ini > hoy.date():
            ini = hoy.date()
        membresias.append((mid, c[1], c[0], pesos(["Plata", "Oro", "Platino"], [60, 30, 10]),
                           random.randint(0, 5000), ini,
                           pesos(["ACTIVA", "VENCIDA", "CANCELADA"], [85, 10, 5])))
    d["membresias"] = membresias

    # ---- ordenes de taquilla + boletos ----
    vendibles = [fid for fid, f in fun_info.items()
                 if f["estado"] == "PROGRAMADA" and f["fecha"] <= hoy - timedelta(hours=1)]
    usados = defaultdict(set)   # funcion -> asientos activos
    ordenes_taq, boletos = [], []
    boleto_id = 0
    while len(ordenes_taq) < N_ORD_TAQ:
        fid = random.choice(vendibles)
        f = fun_info[fid]
        n = pesos([1, 2, 3, 4, 5], [20, 40, 20, 15, 5])
        if len(usados[fid]) + n > f["cap"]:
            continue
        asientos = asientos_libres(usados[fid], f["cap"], n)
        if asientos is None:
            continue
        oid = len(ordenes_taq) + 1
        fecha = f["fecha"] - timedelta(hours=random.randint(1, 72), minutes=random.randint(0, 59))
        cliente = None
        if cli_por_complejo[f["complejo"]] and random.random() < 0.65:
            cand, registro = random.choice(cli_por_complejo[f["complejo"]])
            if registro <= fecha:
                cliente = cand
        canal = pesos(["Web", "App", "Taquilla"], [35, 25, 40])
        if cliente is None and canal != "Taquilla":
            canal = "Taquilla"
        if canal == "Taquilla":
            metodo = pesos(["Efectivo", "Tarjeta"], [50, 50])
        else:
            metodo = pesos(["Tarjeta", "Transferencia"], [80, 20])
        if cliente is not None and random.random() < 0.03:
            metodo = "Puntos"
        anulada = random.random() < 0.02
        subtotal = 0.0
        filas_b = []
        for (fila, num) in asientos:
            if f["tipo"] == "VIP":
                tipo_e, mult = "VIP", 1.0
            else:
                tipo_e = pesos(["Adulto", "Niño", "TerceraEdad"], [65, 22, 13])
                mult = {"Adulto": 1.0, "Niño": 0.7, "TerceraEdad": 0.75}[tipo_e]
            precio_u = round(f["precio"] * mult, 2)
            subtotal += precio_u
            boleto_id += 1
            filas_b.append((boleto_id, f["complejo"], oid, fid, fila, num, tipo_e, precio_u,
                            not anulada))
            if not anulada:
                usados[fid].add((fila, num))
        subtotal = round(subtotal, 2)
        imp = round(subtotal * ISV, 2)
        modif = fecha
        if anulada:
            modif = min(fecha + timedelta(hours=random.randint(1, 48)), hoy)
        ordenes_taq.append((oid, f["complejo"], cliente, fid, canal, metodo, fecha, n,
                            subtotal, imp, round(subtotal + imp, 2),
                            "ANULADA" if anulada else "PAGADA", modif))
        boletos.extend(filas_b)
    d["ordenes_taq"], d["boletos"] = ordenes_taq, boletos

    # ---- ordenes de dulceria + detalle ----
    ordenes_dul, detalle_dul, det_id = [], [], 0
    for oid in range(1, N_ORD_DUL + 1):
        comp = random.randint(1, len(complejos))
        fecha = fecha_aleatoria(inicio, hoy).replace(hour=random.randint(10, 22),
                                                     minute=random.randint(0, 59))
        if fecha > hoy:
            fecha = hoy - timedelta(hours=1)
        cliente = None
        if cli_por_complejo[comp] and random.random() < 0.55:
            cand, registro = random.choice(cli_por_complejo[comp])
            if registro <= fecha:
                cliente = cand
        canal = pesos(["Taquilla", "App", "Web"], [70, 20, 10])
        if cliente is None:
            canal = "Taquilla"
        metodo = (pesos(["Efectivo", "Tarjeta"], [55, 45]) if canal == "Taquilla"
                  else pesos(["Tarjeta", "Transferencia"], [80, 20]))
        total = 0.0
        for prod in random.sample(productos, random.randint(1, 4)):
            cant = random.randint(1, 3)
            sub = round(cant * prod[5], 2)
            total += sub
            det_id += 1
            detalle_dul.append((det_id, comp, oid, prod[0], cant, prod[5], sub))
        anulada = random.random() < 0.015
        modif = min(fecha + timedelta(hours=random.randint(1, 24)), hoy) if anulada else fecha
        ordenes_dul.append((oid, comp, cliente, fecha, canal, metodo, round(total, 2),
                            "ANULADA" if anulada else "PAGADA", modif))
    d["ordenes_dul"], d["detalle_dul"] = ordenes_dul, detalle_dul

    # ---- Mongo ----
    salas_por_complejo = defaultdict(list)
    for s in salas:
        salas_por_complejo[s[1]].append(s[0])
    resenas = []
    for rid in range(1, N_RESENAS + 1):
        peli = random.choice(peliculas)
        comp = random.randint(1, len(complejos))
        cli, _ = random.choice(cli_por_complejo[comp])
        desde = max(peli[6], inicio)
        fecha = fecha_aleatoria(desde, hoy) if desde < hoy else hoy
        resenas.append(dict(resena_id=rid, pelicula_id=peli[0], complejo_id=comp, cliente_id=cli,
                            calificacion_1_5=pesos([1, 2, 3, 4, 5], [5, 10, 25, 35, 25]),
                            comentario=fake.sentence(nb_words=12),
                            tags=random.sample(TAGS, random.randint(1, 3)),
                            fecha_resena=fecha))
    d["resenas"] = resenas

    encuestas = []
    for eid in range(1, N_ENCUESTAS + 1):
        comp = random.randint(1, len(complejos))
        cli, _ = random.choice(cli_por_complejo[comp])
        encuestas.append(dict(
            encuesta_id=eid, complejo_id=comp, sala_id=random.choice(salas_por_complejo[comp]),
            cliente_id=cli,
            limpieza_score=pesos([1, 2, 3, 4, 5], [3, 7, 20, 40, 30]),
            audio_score=pesos([1, 2, 3, 4, 5], [3, 7, 22, 38, 30]),
            atencion_score=pesos([1, 2, 3, 4, 5], [4, 8, 22, 36, 30]),
            comentarios_extra={"aire_acondicionado": random.choice(["frio", "normal", "calido"]),
                               "recomienda": random.random() < 0.8},
            fecha_encuesta=fecha_aleatoria(inicio, hoy)))
    d["encuestas"] = encuestas

    cupones = []
    for cid_ in range(1, N_CUPONES + 1):
        tipo = random.choice(["PORCENTAJE", "MONTO_FIJO"])
        valor = random.choice([5, 10, 15, 20, 25, 30, 50]) if tipo == "PORCENTAJE" \
            else float(random.choice([20, 30, 50, 75, 100, 150]))
        ini = fecha_aleatoria(inicio, hoy)
        cupones.append(dict(cupon_id=cid_, codigo=f"PROMO{cid_:03d}", tipo_descuento=tipo,
                            valor_descuento=valor, aplica_a=random.choice(["Taquilla", "Dulceria"]),
                            fecha_inicio=ini, fecha_fin=ini + timedelta(days=random.randint(15, 180)),
                            activo=random.random() < 0.6))
    d["cupones"] = cupones
    d["_hoy"], d["_inicio"] = hoy, inicio
    return d


def validar(d):
    """Comprobaciones de coherencia y de volumen antes de tocar las bases."""
    minimos = {"funciones": 10000, "compras": 10000, "ordenes_taq": 10000, "boletos": 10000,
               "ordenes_dul": 10000, "detalle_dul": 10000, "resenas": 10000}
    for k, m in minimos.items():
        assert len(d[k]) > m, f"{k} tiene {len(d[k])} filas (minimo {m})"
    assert len({(f[2], f[4]) for f in d["funciones"]}) == len(d["funciones"]), "traslape de salas"
    activos = [(b[1], b[3], b[4], b[5]) for b in d["boletos"] if b[8]]
    assert len(activos) == len(set(activos)), "asiento vendido dos veces"
    func = {f[0]: f for f in d["funciones"]}
    ids_cli = {c[0]: c[1] for c in d["clientes"]}
    for o in d["ordenes_taq"]:
        assert func[o[3]][1] == o[1], "complejo de la orden distinto al de la funcion"
        if o[2] is not None:
            assert ids_cli[o[2]] == o[1], "cliente de otro complejo"
        assert abs(o[8] + o[9] - o[10]) < 0.01, "total de orden incorrecto"
        assert func[o[3]][4] <= d["_hoy"] and o[6] <= d["_hoy"], "venta sobre funcion futura"
    sums = defaultdict(float)
    for b in d["boletos"]:
        sums[b[2]] += b[7]
    for o in d["ordenes_taq"]:
        assert abs(sums[o[0]] - o[8]) < 0.01, "subtotal != suma de boletos"
    dsum = defaultdict(float)
    for x in d["detalle_dul"]:
        dsum[x[2]] += x[6]
    for o in d["ordenes_dul"]:
        assert abs(dsum[o[0]] - o[6]) < 0.01, "total dulceria != suma de detalle"
    print("Validacion en memoria: OK")


# ---------------------------------------------------------------------------
def resumen(d):
    print("Filas generadas:")
    for k, v in d.items():
        if not k.startswith("_"):
            print(f"  {k:15s} {len(v):>8,}")


def cargar_oracle(d, limpiar):
    import oracledb
    con = oracledb.connect(**ORACLE)
    cur = con.cursor()
    cur.execute("SELECT COUNT(*) FROM complejos")
    if cur.fetchone()[0] > 0:
        if not limpiar:
            sys.exit("Oracle ya tiene datos. Usa --limpiar para borrarlos y recargar.")
        for t in ["inventario_dulceria", "compras_inventario", "funciones", "productos_dulceria",
                  "proveedores", "empleados", "peliculas", "distribuidoras", "salas", "complejos"]:
            cur.execute(f"DELETE FROM {t}")
        con.commit()
    sql = {
        "complejos": ("complejos", "(complejo_id, nombre, ciudad, region, direccion, fecha_apertura, activo)", 7),
        "distribuidoras": ("distribuidoras", "(distribuidora_id, nombre, pais, porcentaje_regalia)", 4),
        "salas": ("salas", "(sala_id, complejo_id, numero_sala, tipo_sala, capacidad)", 5),
        "peliculas": ("peliculas", "(pelicula_id, distribuidora_id, titulo, genero, clasificacion, duracion_min, fecha_estreno)", 7),
        "funciones": ("funciones", "(funcion_id, complejo_id, sala_id, pelicula_id, fecha_hora_inicio, precio_base, idioma, estado)", 8),
        "empleados": ("empleados", "(empleado_id, complejo_id, nombre, puesto, salario, fecha_ingreso)", 6),
        "proveedores": ("proveedores", "(proveedor_id, nombre, contacto, categoria)", 4),
        "productos": ("productos_dulceria", "(producto_id, proveedor_id, nombre, categoria, costo_unitario, precio_venta)", 6),
        "compras": ("compras_inventario", "(compra_id, complejo_id, proveedor_id, producto_id, empleado_id, fecha_compra, cantidad, costo_total, estado)", 9),
        "inventario": ("inventario_dulceria", "(complejo_id, producto_id, existencia)", 3),
    }
    for clave in ["complejos", "distribuidoras", "salas", "peliculas", "funciones", "empleados",
                  "proveedores", "productos", "compras", "inventario"]:
        tabla, cols, n = sql[clave]
        binds = ",".join(f":{i}" for i in range(1, n + 1))
        filas = d[clave]
        for i in range(0, len(filas), 5000):
            cur.executemany(f"INSERT INTO {tabla} {cols} VALUES ({binds})", filas[i:i + 5000])
        con.commit()
        print(f"  Oracle  {tabla:20s} {len(filas):>8,}")
    con.close()


def _valor_csv(v):
    if v is None:
        return ""
    if isinstance(v, bool):
        return "t" if v else "f"
    return v


def _copy(cur, tabla, cols, filas):
    buf = io.StringIO()
    w = csv.writer(buf)
    for f in filas:
        w.writerow([_valor_csv(v) for v in f])
    buf.seek(0)
    cur.copy_expert(f"COPY {tabla} ({', '.join(cols)}) FROM STDIN WITH (FORMAT csv)", buf)


def cargar_postgres(d, limpiar):
    import psycopg2
    con = psycopg2.connect(**PG)
    cur = con.cursor()
    cur.execute("SELECT count(*) FROM clientes")
    if cur.fetchone()[0] > 0:
        if not limpiar:
            sys.exit("Postgres ya tiene datos. Usa --limpiar para borrarlos y recargar.")
        cur.execute("TRUNCATE detalle_dulceria, ordenes_dulceria, detalle_boletos, "
                    "ordenes_taquilla, membresias_vip, clientes")
        con.commit()
    plan = [
        ("clientes", ["cliente_id", "complejo_id", "nombre", "email", "genero", "fecha_nacimiento", "fecha_registro"], "clientes"),
        ("membresias_vip", ["membresia_id", "complejo_id", "cliente_id", "nivel", "puntos_acumulados", "fecha_inicio", "estado"], "membresias"),
        ("ordenes_taquilla", ["orden_taquilla_id", "complejo_id", "cliente_id", "funcion_id", "canal_venta", "metodo_pago", "fecha_compra", "total_boletos", "subtotal", "impuestos", "total", "estado", "fecha_modificacion"], "ordenes_taq"),
        ("detalle_boletos", ["boleto_id", "complejo_id", "orden_taquilla_id", "funcion_id", "fila_asiento", "numero_asiento", "tipo_entrada", "precio_unitario", "activo"], "boletos"),
        ("ordenes_dulceria", ["orden_dulceria_id", "complejo_id", "cliente_id", "fecha_compra", "canal_venta", "metodo_pago", "total", "estado", "fecha_modificacion"], "ordenes_dul"),
        ("detalle_dulceria", ["detalle_id", "complejo_id", "orden_dulceria_id", "producto_id", "cantidad", "precio_unitario", "subtotal"], "detalle_dul"),
    ]
    for tabla, cols, clave in plan:
        _copy(cur, tabla, cols, d[clave])
        con.commit()
        print(f"  Postgres {tabla:19s} {len(d[clave]):>8,}")
    con.close()


def cargar_mongo(d, limpiar):
    from pymongo import MongoClient
    db = MongoClient(MONGO_URI)[MONGO_DB]
    if db.resenas_peliculas.count_documents({}) > 0:
        if not limpiar:
            sys.exit("Mongo ya tiene datos. Usa --limpiar para borrarlos y recargar.")
        for c in ["resenas_peliculas", "encuestas_sala", "promociones_cupones"]:
            db[c].delete_many({})
    for coleccion, clave in [("resenas_peliculas", "resenas"), ("encuestas_sala", "encuestas"),
                             ("promociones_cupones", "cupones")]:
        docs = d[clave]
        for i in range(0, len(docs), 5000):
            db[coleccion].insert_many(docs[i:i + 5000])
        print(f"  Mongo    {coleccion:19s} {len(docs):>8,}")


def main():
    ap = argparse.ArgumentParser(description="Generador de datos de la cadena de cines")
    ap.add_argument("--limpiar", action="store_true", help="borra los datos existentes antes de cargar")
    ap.add_argument("--solo-generar", action="store_true", help="genera y valida sin conectar a las bases")
    args = ap.parse_args()

    d = generar()
    resumen(d)
    validar(d)
    if args.solo_generar:
        return
    print("Cargando...")
    cargar_oracle(d, args.limpiar)
    cargar_postgres(d, args.limpiar)
    cargar_mongo(d, args.limpiar)
    print("Listo. Carga completa en las 3 bases.")


if __name__ == "__main__":
    main()
