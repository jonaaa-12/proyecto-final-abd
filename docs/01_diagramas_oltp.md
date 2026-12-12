# Diagramas de las bases transaccionales (OLTP)

## 1. Oracle `OLTP_CINE_OPERACIONES` (esquema CINE_OLTP)

```mermaid
erDiagram
  COMPLEJOS ||--o{ SALAS : tiene
  COMPLEJOS ||--o{ FUNCIONES : programa
  COMPLEJOS ||--o{ EMPLEADOS : emplea
  COMPLEJOS ||--o{ COMPRAS_INVENTARIO : recibe
  COMPLEJOS ||--o{ INVENTARIO_DULCERIA : almacena
  SALAS ||--o{ FUNCIONES : aloja
  DISTRIBUIDORAS ||--o{ PELICULAS : distribuye
  PELICULAS ||--o{ FUNCIONES : se_proyecta
  PROVEEDORES ||--o{ PRODUCTOS_DULCERIA : suministra
  PROVEEDORES ||--o{ COMPRAS_INVENTARIO : vende
  PRODUCTOS_DULCERIA ||--o{ COMPRAS_INVENTARIO : se_compra
  PRODUCTOS_DULCERIA ||--o{ INVENTARIO_DULCERIA : existencia
  EMPLEADOS ||--o{ COMPRAS_INVENTARIO : registra

  COMPLEJOS { number complejo_id PK
              varchar nombre
              varchar ciudad
              varchar region
              varchar direccion
              date fecha_apertura
              number activo }
  SALAS { number sala_id PK
          number complejo_id FK
          number numero_sala
          varchar tipo_sala
          number capacidad }
  DISTRIBUIDORAS { number distribuidora_id PK
                   varchar nombre
                   varchar pais
                   number porcentaje_regalia }
  PELICULAS { number pelicula_id PK
              number distribuidora_id FK
              varchar titulo
              varchar genero
              varchar clasificacion
              number duracion_min
              date fecha_estreno }
  FUNCIONES { number funcion_id PK
              number complejo_id FK
              number sala_id FK
              number pelicula_id FK
              timestamp fecha_hora_inicio
              number precio_base
              varchar idioma
              varchar estado }
  EMPLEADOS { number empleado_id PK
              number complejo_id FK
              varchar nombre
              varchar puesto
              number salario
              date fecha_ingreso }
  PROVEEDORES { number proveedor_id PK
                varchar nombre
                varchar contacto
                varchar categoria }
  PRODUCTOS_DULCERIA { number producto_id PK
                       number proveedor_id FK
                       varchar nombre
                       varchar categoria
                       number costo_unitario
                       number precio_venta }
  COMPRAS_INVENTARIO { number compra_id PK
                       number complejo_id FK
                       number proveedor_id FK
                       number producto_id FK
                       number empleado_id FK
                       date fecha_compra
                       number cantidad
                       number costo_total
                       varchar estado }
  INVENTARIO_DULCERIA { number complejo_id PK
                        number producto_id PK
                        number existencia }
```

## 2. PostgreSQL + Citus `oltp_cine_taquilla`

Todas las tablas distribuidas usan `complejo_id` como llave de distribución y están colocadas
(`colocate_with => 'clientes'`). Los catálogos `cat_*` son tablas de referencia (replicadas).
`funcion_id` y `producto_id` son referencias lógicas a Oracle (no hay FK entre motores).

```mermaid
erDiagram
  CLIENTES ||--o{ MEMBRESIAS_VIP : tiene
  CLIENTES ||--o{ ORDENES_TAQUILLA : compra
  CLIENTES ||--o{ ORDENES_DULCERIA : compra
  ORDENES_TAQUILLA ||--|{ DETALLE_BOLETOS : contiene
  ORDENES_DULCERIA ||--|{ DETALLE_DULCERIA : contiene
  CAT_NIVEL_VIP ||--o{ MEMBRESIAS_VIP : nivel
  CAT_CANAL_VENTA ||--o{ ORDENES_TAQUILLA : canal
  CAT_METODO_PAGO ||--o{ ORDENES_TAQUILLA : pago
  CAT_TIPO_ENTRADA ||--o{ DETALLE_BOLETOS : tipo

  CLIENTES { bigint cliente_id PK
             int complejo_id PK "shard key"
             text nombre
             text email
             char genero
             date fecha_nacimiento
             timestamptz fecha_registro }
  MEMBRESIAS_VIP { bigint membresia_id PK
                   int complejo_id PK
                   bigint cliente_id FK
                   text nivel FK
                   int puntos_acumulados
                   date fecha_inicio
                   text estado }
  ORDENES_TAQUILLA { bigint orden_taquilla_id PK
                     int complejo_id PK
                     bigint cliente_id FK
                     bigint funcion_id "ref. Oracle"
                     text canal_venta FK
                     text metodo_pago FK
                     timestamptz fecha_compra
                     int total_boletos
                     numeric subtotal
                     numeric impuestos
                     numeric total
                     text estado
                     timestamptz fecha_modificacion }
  DETALLE_BOLETOS { bigint boleto_id PK
                    int complejo_id PK
                    bigint orden_taquilla_id FK
                    bigint funcion_id
                    char fila_asiento
                    int numero_asiento
                    text tipo_entrada FK
                    numeric precio_unitario
                    boolean activo }
  ORDENES_DULCERIA { bigint orden_dulceria_id PK
                     int complejo_id PK
                     bigint cliente_id FK
                     timestamptz fecha_compra
                     text canal_venta FK
                     text metodo_pago FK
                     numeric total
                     text estado
                     timestamptz fecha_modificacion }
  DETALLE_DULCERIA { bigint detalle_id PK
                     int complejo_id PK
                     bigint orden_dulceria_id FK
                     int producto_id "ref. Oracle"
                     int cantidad
                     numeric precio_unitario
                     numeric subtotal }
```

## 3. MongoDB `oltp_cine_experiencia` (muestras JSON)

`resenas_peliculas`
```json
{
  "resena_id": 1,
  "pelicula_id": 42,
  "complejo_id": 3,
  "cliente_id": 1587,
  "calificacion_1_5": 4,
  "comentario": "Muy buena fotografía, el final se siente apresurado.",
  "tags": ["fotografia", "final", "sala_vip"],
  "fecha_resena": { "$date": "2026-03-14T21:30:00Z" }
}
```

`encuestas_sala`
```json
{
  "encuesta_id": 1,
  "complejo_id": 3,
  "sala_id": 17,
  "cliente_id": 1587,
  "limpieza_score": 5,
  "audio_score": 4,
  "atencion_score": 5,
  "comentarios_extra": { "aire_acondicionado": "frio", "recomienda": true },
  "fecha_encuesta": { "$date": "2026-03-14T23:55:00Z" }
}
```

`promociones_cupones`
```json
{
  "cupon_id": 1,
  "codigo": "MARTES2X1",
  "tipo_descuento": "PORCENTAJE",
  "valor_descuento": 50,
  "aplica_a": "Taquilla",
  "fecha_inicio": { "$date": "2026-01-01T00:00:00Z" },
  "fecha_fin": { "$date": "2026-12-31T00:00:00Z" },
  "activo": true
}
```
