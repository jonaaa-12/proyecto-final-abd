-- Ejecutar como SYSTEM en OLTP_Oracle (localhost:1523, servicio FREEPDB1)
-- Esquema del OLTP operativo de la cadena de cines.
CREATE USER cine_oltp IDENTIFIED BY Cine123 QUOTA UNLIMITED ON users;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE PROCEDURE,
      CREATE VIEW, CREATE TRIGGER, CREATE JOB TO cine_oltp;
