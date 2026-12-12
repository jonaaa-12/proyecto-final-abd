# Bateria de pruebas tipo revision del ingeniero. Uso (desde C:\Users\ordon\proyecto-abd):
#   powershell -ExecutionPolicy Bypass -File .\09_pruebas\probar_ingeniero.ps1
Set-Location (Split-Path $PSScriptRoot -Parent)
$log = Join-Path $PSScriptRoot "resultado_ingeniero.log"
"== Pruebas del ingeniero $(Get-Date) ==" | Out-File $log -Encoding utf8
function Out-Log($lines) { $lines | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append }
function Id($texto, $clave) { $m = [regex]::Match(($texto -join "`n"), "$clave=(\d+)"); if ($m.Success) { $m.Groups[1].Value } else { "0" } }

"`n########## 1. FORMULARIOS 1-3 (Oracle OLTP) ##########" | Out-Log
$r1 = Get-Content .\09_pruebas\i1_formularios_oracle.sql -Raw | docker compose exec -T oracle-oltp sqlplus -s cine_oltp/Cine123@//localhost/FREEPDB1 2>&1
Out-Log $r1
$peli = Id $r1 "QA_PELICULA"; $fun = Id $r1 "QA_FUNCION"; $compra = Id $r1 "QA_COMPRA"; $compraA = Id $r1 "QA_COMPRA_ANULADA"

"`n########## 2. FORMULARIOS 4-5 (Citus) ##########" | Out-Log
$r2 = Get-Content .\09_pruebas\i2_formularios_citus.sql -Raw | docker compose exec -T citus-coordinator psql -U postgres -d oltp_cine_taquilla -v fun=$fun 2>&1
Out-Log $r2
$cli = Id $r2 "QA_CLIENTE"; $orda = Id $r2 "QA_ORDEN_A"; $ordb = Id $r2 "QA_ORDEN_B"; $ordc = Id $r2 "QA_ORDEN_C"
$ordd = Id $r2 "QA_DULCE_D"; $orde = Id $r2 "QA_DULCE_E"

"`n########## 3. MONGODB ##########" | Out-Log
$js = "var peli = $peli; var cli = $cli;`n" + (Get-Content .\09_pruebas\i3_mongo.js -Raw)
$r3 = $js | docker compose exec -T mongo mongosh --quiet 2>&1
Out-Log $r3
$resena = Id $r3 "QA_RESENA"

"`n########## 4. DWH: flujo completo, calidad, conciliacion, idempotencia y jobs ##########" | Out-Log
"ids: pelicula=$peli funcion=$fun compra=$compra/$compraA cliente=$cli ordenes=$orda,$ordb,$ordc dulceria=$ordd,$orde resena=$resena" | Out-Log
$defs = "SET DEFINE ON`nDEFINE qa_peli=$peli`nDEFINE qa_compra=$compra`nDEFINE qa_compra_anulada=$compraA`nDEFINE qa_cli=$cli`nDEFINE qa_orda=$orda`nDEFINE qa_ordb=$ordb`nDEFINE qa_ordc=$ordc`nDEFINE qa_ordd=$ordd`nDEFINE qa_orde=$orde`nDEFINE qa_resena=$resena`n"
$r4 = ($defs + (Get-Content .\09_pruebas\i4_dwh.sql -Raw)) | docker compose exec -T oracle-dwh sqlplus -s dwh_cine/Dwh12345@//localhost/FREEPDB1 2>&1
Out-Log $r4

"`n########## 5. SEGURIDAD (usuario bi_cine) ##########" | Out-Log
$r5 = Get-Content .\09_pruebas\i5_seguridad_bi.sql -Raw | docker compose exec -T oracle-dwh sqlplus -s bi_cine/Bi12345@//localhost/FREEPDB1 2>&1
Out-Log $r5

$todo = ($r1 + $r2 + $r3 + $r4 + $r5) -join "`n"
$ok = ([regex]::Matches($todo, "\[OK\]")).Count; $ko = ([regex]::Matches($todo, "\[FALLA\]")).Count
"`n==================== TOTAL: $ok pruebas OK, $ko FALLAS ====================" | Out-Log
