# #4461 — el instalador nuevo ($Msi) no borra lo que no es suyo: configuración de Print en su carpeta e impresoras de Windows. Nada sale a la calle.
# $Viejo = nuestro 1.4.6: esa versión y las anteriores vacían su carpeta al quitarse
param([Parameter(Mandatory)][string]$Msi, [Parameter(Mandatory)][string]$Viejo)
$ErrorActionPreference = 'Stop'
$W = "$env:RUNNER_TEMP\pr"; New-Item -ItemType Directory -Force $W | Out-Null; $App = 'Soporte Remoto Factupos'; $malas = 0
function Vale([string]$que, [bool]$ok, $dato = '') { if ($ok) { "  OK   $que" } else { $script:malas++; "  MAL  $que  [$dato]" } }
function Msi([string]$args_) { (Start-Process msiexec "$args_ /passive /norestart /l*v `"$W\ultimo.log`"" -Wait -PassThru).ExitCode }   # /passive: igual que FactuPOS Print
function Version { "$((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object { $_.DisplayName -in $App, 'FactuPOS Soporte' }).DisplayVersion)" }
function Id([string]$c) { for ($i = 0; $i -lt 5; $i++) { $r = (& "$c\$App.exe" --get-id | Out-String).Trim(); if ($r -match '^\d{6,12}$') { return $r }; Start-Sleep 3 }; '' }
function Anda { "$((Get-Service $App -ErrorAction SilentlyContinue).Status)" -eq 'Running' }
function Poner([string]$c) { New-Item -ItemType Directory -Force "$c\respaldo" | Out-Null; Set-Content "$c\config.json" '{"queue":"301","printer":"Caja"}'; Copy-Item "$env:windir\System32\ping.exe" "$c\FactuPOS-Print.exe"; Set-Content "$c\respaldo\a.txt" 'x' }
function Sigue([string]$c) { (Test-Path "$c\FactuPOS-Print.exe") -and (Test-Path "$c\respaldo\a.txt") -and (Get-Content "$c\config.json" -Raw) -like '*301*' }
function Sacar([string]$c) { Remove-Item "$c\config.json", "$c\FactuPOS-Print.exe"; Remove-Item "$c\respaldo" -Recurse }

Invoke-WebRequest 'https://soportereal.com/software/factupos-app/windows/Factupos-SoporteRemoto.msi' -OutFile "$W\antes.msi"
Add-Content "$env:windir\System32\drivers\etc\hosts" "`n127.0.0.1 soportereal.com`n127.0.0.1 remote.factupos.com`n127.0.0.1 api.rustdesk.com`n127.0.0.1 rs-ny.rustdesk.com"; ipconfig /flushdns | Out-Null
"== Una impresora del cliente, predeterminada"
Add-PrinterDriver 'Generic / Text Only' -ErrorAction SilentlyContinue; $drv = (Get-PrinterDriver | Where-Object Name -in 'Generic / Text Only', 'Microsoft Print To PDF' | Select-Object -First 1).Name
Add-PrinterPort 'FP_PRUEBA' -PrinterHostAddress '10.9.9.9'; Add-Printer 'Caja' -DriverName $drv -PortName 'FP_PRUEBA'; (New-Object -ComObject WScript.Network).SetDefaultPrinter('Caja')
function Impresora { $p = Get-CimInstance Win32_Printer -Filter "Name='Caja'"; "$($p.PortName)|$($p.Default)|$($p.DriverName)" }
$imp = Impresora; "  $imp"

$sub = "\$App"
"== Instalar por primera vez en la carpeta de Print: va a una carpeta propia"
$c = 'C:\FactuPOS'; Poner $c; $r = Msi "/i `"$Msi`" INSTALLFOLDER=`"$c`""; Start-Sleep 12
Vale 'se instala aparte' ($r -in 0, 3010 -and (Test-Path "$c$sub\$App.exe") -and -not (Test-Path "$c\$App.exe")) "$r · $(Version)"; Vale 'lo de Print sigue' (Sigue $c)
$r = Msi "/x `"$Msi`""; Vale 'se desinstala' ($r -in 0, 3010 -and -not (Version)) "$r · $(Version)"; Vale 'lo de Print sigue' (Sigue $c); Sacar $c

"== Uno viejo (1.4.6) en esa carpeta, y Print puesto después"
$r = Msi "/i `"$Viejo`" INSTALLFOLDER=`"$c`""; Start-Sleep 15; $v = Version; $id = Id $c; Vale 'el viejo anda' ((Anda) -and $id -and $v -like '1.4.6*') "$r · $v"
Poner $c; $r = Msi "/i `"$Msi`""; Vale 'no se actualiza' ($r -eq 1603 -and (Version) -eq $v) "$r · $(Version)"; Vale 'dice por qué' ([bool](Select-String -Path "$W\ultimo.log" -Pattern 'cosas que no son de FactuPOS Soporte' -Quiet))
Vale 'lo de Print sigue' (Sigue $c); Vale 'el Soporte sigue andando' (Anda); Vale 'con su ID' ((Id $c) -eq $id)
$r = Msi "/i `"$Msi`" INSTALLFOLDER=`"C:\Otra`""; Vale 'tampoco si se elige otra carpeta' ($r -eq 1603 -and (Version) -eq $v -and (Sigue $c)) "$r · $(Version)"

"== Sin nada ajeno, se actualiza"
Sacar $c; Set-Content "$c\desktop.ini" 'x'; $r = Msi "/i `"$Msi`""; Start-Sleep 15
Vale 'queda el nuevo' ($r -in 0, 3010 -and (Version) -like '1.5.*') "$r · $v · $(Version)"; Vale 'anda' (Anda); Vale 'mismo ID' ((Id "$c$sub") -eq $id) (Id "$c$sub")
Vale 'la impresora del cliente sigue igual' ((Impresora) -eq $imp) (Impresora)
Poner $c; $r = Msi "/x `"$Msi`""; Vale 'se desinstala' ($r -in 0, 3010 -and -not (Version)) "$r · $(Version)"; Vale 'lo de Print sigue' (Sigue $c); Vale 'la impresora también' ((Impresora) -eq $imp) (Impresora)

"== El viejo en la carpeta de siempre"
$c = "C:\Program Files$sub"; $r = Msi "/i `"$Viejo`" INSTALLFOLDER=`"$c`""; Start-Sleep 15; $v = Version; $id = Id $c; Vale 'el viejo anda' ((Anda) -and $id) "$r · $v"
"  en la carpeta: $((Get-ChildItem $c | Where-Object Extension -ne '.dll').Name -join ', ')"
Set-Content "$c\config.json" '{"queue":"301"}'; $r = Msi "/i `"$Msi`""; Vale 'con algo ajeno ahí, tampoco' ($r -eq 1603 -and (Version) -eq $v -and (Test-Path "$c\config.json")) "$r · $(Version)"
Remove-Item "$c\config.json"; $r = Msi "/i `"$Msi`""; Start-Sleep 15
Vale 'sin eso, se actualiza' ($r -in 0, 3010 -and (Version) -like '1.5.*') "$r · $(Version)"; Vale 'mismo ID' ((Id $c) -eq $id); Vale 'anda' (Anda)
Msi "/x `"$Msi`"" | Out-Null

"== Control: lo mismo con el 1.5.3 publicado, sin el freno"
$c = 'C:\Control'; Msi "/i `"$Viejo`" INSTALLFOLDER=`"$c`"" | Out-Null; Start-Sleep 12; Poner $c; $r = Msi "/i `"$W\antes.msi`""; Vale '(sin el freno, lo de Print se pierde: el riesgo es de verdad)' (-not (Sigue $c)) "$r · $(Version)"
if ($malas) { Get-Content "$W\ultimo.log" | Select-Object -Last 60; throw "$malas pruebas mal" }; 'todo bien'; exit 0
