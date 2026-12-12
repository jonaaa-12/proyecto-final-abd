SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
-- DB Link Oracle -> Oracle (homogeneo) desde DWH_CINE hacia OLTP_CINE_OPERACIONES.
-- Se ejecuta como SYSTEM; el procedimiento (definer rights) crea el link dentro del esquema dwh_cine.
ALTER SESSION SET CURRENT_SCHEMA = dwh_cine;
CREATE OR REPLACE PROCEDURE sp_crear_link(p_nombre VARCHAR2, p_user VARCHAR2, p_pass VARCHAR2, p_dsn VARCHAR2) AS
BEGIN
  BEGIN EXECUTE IMMEDIATE 'DROP DATABASE LINK ' || p_nombre; EXCEPTION WHEN OTHERS THEN NULL; END;
  EXECUTE IMMEDIATE 'CREATE DATABASE LINK ' || p_nombre || ' CONNECT TO ' || p_user ||
                    ' IDENTIFIED BY "' || p_pass || '" USING ''' || p_dsn || '''';
END;
/
BEGIN dwh_cine.sp_crear_link('LNK_OLTP_ORACLE', 'cine_oltp', 'Cine123', 'oracle-oltp:1521/FREEPDB1'); END;
/
EXIT
