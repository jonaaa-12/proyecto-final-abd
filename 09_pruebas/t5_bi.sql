SET LINESIZE 200 PAGESIZE 100 FEEDBACK OFF
COLUMN vista FORMAT A30
PROMPT ===== T5 BI (usuario bi_cine): vistas de reportes y dashboards =====
SELECT 'V_RPT1_INGRESOS_PELICULA' vista, COUNT(*) n FROM dwh_cine.v_rpt1_ingresos_pelicula UNION ALL
SELECT 'V_RPT2_VENTAS_MENSUALES', COUNT(*) FROM dwh_cine.v_rpt2_ventas_mensuales UNION ALL
SELECT 'V_RPT3_OCUPACION', COUNT(*) FROM dwh_cine.v_rpt3_ocupacion UNION ALL
SELECT 'V_RPT4_DULCERIA_PRODUCTOS', COUNT(*) FROM dwh_cine.v_rpt4_dulceria_productos UNION ALL
SELECT 'V_RPT5_SATISFACCION', COUNT(*) FROM dwh_cine.v_rpt5_satisfaccion UNION ALL
SELECT 'V_DASH1_CLIENTES_VIP', COUNT(*) FROM dwh_cine.v_dash1_clientes_vip UNION ALL
SELECT 'V_DASH2_COMPRAS_PROVEEDOR', COUNT(*) FROM dwh_cine.v_dash2_compras_proveedor;
EXIT
