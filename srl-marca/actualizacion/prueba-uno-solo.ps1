# #5019 — con un Soporte viejo DE VERDAD ya instalado, se pone el nuevo: tiene que quedar uno solo, con el ID del viejo.
# Con -Msi se prueba ese instalador tal como sale (ya trae el actualizador adentro); con -Exe, el publicado más un actualizador recién compilado.
# x86: RustDesk de 32 bits, más un sobrante con nuestro mismo nombre en Program Files (x86) · carpeta: .msi en otra carpeta, y cortes a mitad
# dos: uno de 64 y otro de 32 bits a la vez
# compartida: el viejo está en una carpeta con cosas de la persona: no se toca nada
# ajeno: un RustDesk que no es nuestro · falla: el nuevo no arranca y tiene que seguir el viejo. Nada sale a la calle.
param([Parameter(Mandatory)][ValidateSet('x86','carpeta','ajeno','falla','dos','compartida')][string]$Parte, [string]$Exe, [string]$Msi)
$ErrorActionPreference = 'Stop'
$W = "$env:RUNNER_TEMP\u"; New-Item -ItemType Directory -Force $W | Out-Null
$Dir = 'C:\Program Files\FactuPOS Actualizacion'; $App = 'Soporte Remoto Factupos'; $V = 'RustDesk'; $Mio = '987654321'
$Cfg = "$env:windir\ServiceProfiles\LocalService\AppData\Roaming"
$malas = 0
function Vale([string]$que, [bool]$ok, $dato = '') { if ($ok) { "  OK   $que" } else { $script:malas++; "  MAL  $que  [$dato]" } }
function IdDe([string]$e) { for ($i = 0; $i -lt 5; $i++) { $r = (& $e --get-id | Out-String).Trim(); if ($r -match '^\d{6,12}$') { return $r }; Start-Sleep 3 }; '' }
function Entradas { Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -in $App, 'FactuPOS Soporte', $V -or $_.PSChildName -in $V } }
function Servicio([string]$n) { "$((Get-Service $n -ErrorAction SilentlyContinue).Status)" }
function Registro { if (Test-Path "$Dir\registro.txt") { Get-Content "$Dir\registro.txt" -Encoding UTF8 } }
function Tarea { Start-ScheduledTask 'FactuPOS Actualizacion' }
function Espera([int]$seg = 420) { $n = 0; do { Start-Sleep 3; $n += 3 } while ((Get-ScheduledTask 'FactuPOS Actualizacion').State -eq 'Running' -and $n -lt $seg) }
function Queda([string]$carpeta) {
    Vale 'el viejo ya no está' (-not (Test-Path "$carpeta\$V.exe")) $carpeta; Vale 'ni su carpeta' (-not (Test-Path $carpeta)) ((Get-ChildItem $carpeta -Recurse -ErrorAction SilentlyContinue | Select-Object -First 5) -join ', ')
    Vale 'ni su servicio' ((Servicio $V) -eq '') (Servicio $V)
    $e = @(Entradas); Vale 'una sola entrada en Windows' ($e.Count -eq 1) (($e | ForEach-Object { "$($_.DisplayName) $($_.DisplayVersion)" }) -join ' | ')
    $i = @(Get-ChildItem "$env:PUBLIC\Desktop", "$env:USERPROFILE\Desktop" -Filter *.lnk -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'Soporte|RustDesk' }); Vale 'un solo ícono' ($i.Count -eq 1) ($i.Name -join ', ')
    Vale 'el nuevo anda' ((Servicio $App) -eq 'Running'); Vale 'con el ID del viejo' ((IdDe $Nuevo) -eq $Mio) (IdDe $Nuevo)
    Vale 'no deja copias ni pasos' (-not (Test-Path "$Dir\pase") -and -not (Test-Path "$Dir\paso.txt"))
    Vale 'lo anota' ([bool]((Registro) -like '*quedó un solo Soporte*'))
}
$Nuevo = "C:\Program Files\$App\$App.exe"

"== El viejo"
$b = 'https://github.com/rustdesk/rustdesk/releases/download/1.4.6/rustdesk-1.4.6-'
if ($Parte -in 'carpeta', 'compartida') { Invoke-WebRequest "${b}x86_64.msi" -OutFile "$W\v.msi" } else { Invoke-WebRequest "$b$(if ($Parte -eq 'x86') { 'x86-sciter' } else { 'x86_64' }).exe" -OutFile "$W\v.exe" }
if ($Msi) { Copy-Item $Msi "$W\n.msi"; $f = Get-AuthenticodeSignature "$W\n.msi"; Vale 'el instalador viene firmado' ($f.Status -eq 'Valid' -and $f.SignerCertificate.Subject -like '*Soporte Real S.R.L.*') $f.Status }
else { Invoke-WebRequest 'https://soportereal.com/software/factupos-app/windows/Factupos-SoporteRemoto.msi' -OutFile "$W\n.msi" }
Add-Content "$env:windir\System32\drivers\etc\hosts" "`n127.0.0.1 soportereal.com`n127.0.0.1 remote.factupos.com`n127.0.0.1 api.rustdesk.com`n127.0.0.1 rs-ny.rustdesk.com`n127.0.0.1 rs-sg.rustdesk.com`n127.0.0.1 rs-cn.rustdesk.com"
ipconfig /flushdns | Out-Null
if ($Parte -in 'carpeta', 'compartida') { $p = Start-Process msiexec "/i `"$W\v.msi`" /qn /norestart INSTALLFOLDER=`"C:\Otra Carpeta\Cosas de la oficina`"" -Wait -PassThru; "  msi: $($p.ExitCode)" }
else { Start-Process "$W\v.exe" '--silent-install'; for ($i = 0; $i -lt 40 -and (Servicio $V) -ne 'Running'; $i++) { Start-Sleep 3 } }
Start-Sleep 8
if ($Parte -eq 'dos') {   # encima, el de 32 bits: se queda con el servicio y deja la carpeta del otro
    Invoke-WebRequest "${b}x86-sciter.exe" -OutFile "$W\v32.exe"; Start-Process "$W\v32.exe" '--silent-install'
    $x86 = "C:\Program Files (x86)\$V\$V.exe"; for ($i = 0; $i -lt 40 -and -not ((Test-Path $x86) -and (Servicio $V) -eq 'Running'); $i++) { Start-Sleep 3 }; Start-Sleep 8
    if (-not (Test-Path "C:\Program Files\$V\$V.exe")) { New-Item -ItemType Directory -Force "C:\Program Files\$V" | Out-Null; Copy-Item "$W\v.exe" "C:\Program Files\$V\$V.exe"; '  (el de 32 quitó al de 64: se repone su carpeta)' }
    Vale 'hay dos a la vez' ((Test-Path $x86) -and (Test-Path "C:\Program Files\$V\$V.exe"))
}
if ($Parte -eq 'compartida') { $c = 'C:\Otra Carpeta\Cosas de la oficina'; New-Item -ItemType Directory "$c\Fotos" | Out-Null; Set-Content "$c\Fotos\a.txt" 'hola'; Set-Content "$c\Planilla.xlsx" 'x'; Copy-Item "$env:windir\System32\ping.exe" "$c\otro.exe"; $otro = Start-Process "$c\otro.exe" '-t 127.0.0.1' -PassThru }
$svc = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$V").ImagePath; $Viejo = [regex]::Match($svc, '^"?(.+?\.exe)').Groups[1].Value; $De = Split-Path $Viejo
"  $Viejo · entradas: $((Entradas | ForEach-Object { $_.PSPath -replace '.*SOFTWARE' }) -join ' | ')"
Vale 'está instalado y anda' ((Test-Path $Viejo) -and (Servicio $V) -eq 'Running')
$m = [IO.File]::ReadAllBytes($Viejo); $pe = [BitConverter]::ToInt32($m, 60); $bits = if ([BitConverter]::ToUInt16($m, $pe + 4) -eq 0x14c) { 32 } else { 64 }; "  programa de $bits bits"
if ($Parte -eq 'x86') { Vale 'es de 32 bits de verdad' ($bits -eq 32) }
# Un ID propio: si fuera el que sale solo de la placa de red, el nuevo podría dar el mismo sin haber pasado nada
Stop-Service $V -Force; Get-Process $V -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
$t = "$Cfg\$V\config\$V.toml"; $x = Get-Content $t -Raw; $x = ($x -replace "(?m)^(enc_)?id = .*\r?\n", ''); [IO.File]::WriteAllText($t, "id = '$Mio'`n" + $x)
if ($Parte -ne 'ajeno') { $t2 = "$Cfg\$V\config\${V}2.toml"; $y = if (Test-Path $t2) { (Get-Content $t2 -Raw) -replace '(?ms)^\[options\].*', '' } else { '' }; [IO.File]::WriteAllText($t2, $y + "`n[options]`ncustom-rendezvous-server = 'remote.factupos.com'`n") }
Start-Service $V; Start-Sleep 10; $i1 = IdDe $Viejo; Vale 'contesta el ID puesto' ($i1 -eq $Mio) $i1
if ($Parte -eq 'x86') {   # sobrante de una instalación vieja con nuestro nombre, de 32 bits
    New-Item -ItemType Directory "C:\Program Files (x86)\$App" | Out-Null; Copy-Item $Viejo "C:\Program Files (x86)\$App\$App.exe"
    $k = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$App"; New-Item $k | Out-Null
    Set-ItemProperty $k DisplayName $App; Set-ItemProperty $k InstallLocation "C:\Program Files (x86)\$App"; Set-ItemProperty $k DisplayVersion '1.4.5'
}

"== Se instala el nuevo"
$p = Start-Process msiexec "/i `"$W\n.msi`" /qn /norestart" -Wait -PassThru; Vale 'se instala' ($p.ExitCode -in 0, 3010) $p.ExitCode
if ($Msi) { Espera; if ($Parte -eq 'ajeno') { $i2 = IdDe $Nuevo; Vale 'el nuevo tiene su propio ID' ($i2 -and $i2 -ne $Mio) } }
else { Start-Sleep 12; $i2 = IdDe $Nuevo; Vale '(antes de limpiar tiene otro ID)' ($i2 -and $i2 -ne $Mio) $i2.Length }
if ($Parte -eq 'falla') { $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$App"; $bien = (Get-ItemProperty $k).ImagePath; Set-ItemProperty $k ImagePath 'C:\Windows\System32\whoami.exe' }
if ($Parte -eq 'x86' -and -not $Msi) { $cm = Start-Process $Viejo '--cm' -PassThru; Start-Sleep 4 }
if ($Msi) { $f = Get-AuthenticodeSignature "$Dir\FactuPOS-Actualizacion.exe"; Vale 'el actualizador queda puesto y firmado' ($f.Status -eq 'Valid') $f.Status }
else { $p = Start-Process $Exe '--instalar' -Wait -PassThru; Vale 'el actualizador queda puesto' ($p.ExitCode -eq 0) $p.ExitCode }

if ($Parte -eq 'x86') {
    Espera
    if ($Msi) { }
    elseif ($cm.HasExited) { '  (--cm no se quedó abierto: no se pudo probar la sesión)' } else { Vale 'con una sesión abierta, espera' ((Test-Path $Viejo) -and [bool]((Registro) -like '*sesión abierta*')) ((Registro) -join ' | '); Stop-Process -Id $cm.Id -Force }
    Tarea; Espera; Queda $De
    Vale 'y el sobrante con nuestro nombre tampoco' (-not (Test-Path "C:\Program Files (x86)\$App") -and -not (Test-Path "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$App"))
    $n = @(Registro).Count; Tarea; Espera; Vale 'otra vuelta no vuelve a tocar nada' (-not ((Registro | Select-Object -Skip $n) -like '*Soporte:*')) ((Registro | Select-Object -Skip $n) -join ' | ')
}
elseif ($Parte -eq 'carpeta') {
    # Corte de luz: se mata el actualizador en cada paso y se vuelve a correr
    foreach ($paso in 'pasando', 'quitando') {
        for ($i = 0; $i -lt 1200; $i++) { $t = Get-Content "$Dir\paso.txt" -Raw -ErrorAction SilentlyContinue; if ($t -like "$paso*") { break }; Start-Sleep -Milliseconds 100 }
        Start-Sleep -Milliseconds $(if ($paso -eq 'pasando') { 1500 } else { 300 })
        Get-Process FactuPOS-Actualizacion -ErrorAction SilentlyContinue | Stop-Process -Force; Get-Process msiexec -ErrorAction SilentlyContinue | Out-Null
        Start-Sleep 5; $t = Get-Content "$Dir\paso.txt" -Raw -ErrorAction SilentlyContinue
        Vale "cortado en «$paso»: el paso queda anotado" ($t -like "$paso*") $t
        if ($paso -eq 'pasando') { Vale 'y el viejo sigue ahí' (Test-Path $Viejo) }
        Tarea
    }
    # el desinstalador de Windows sigue solo aunque maten al que lo llamó: si todavía está en eso, se termina a la vuelta siguiente
    Espera; Tarea; Espera; Queda $De
}
elseif ($Parte -eq 'compartida') {
    Espera; Tarea; Espera
    Vale 'lo de la persona sigue ahí' ((Get-Content "$c\Fotos\a.txt") -eq 'hola' -and (Test-Path "$c\Planilla.xlsx") -and (Test-Path "$c\otro.exe")); Vale 'y su programa, abierto' (-not $otro.HasExited)
    Vale 'el viejo sigue andando' ((Test-Path $Viejo) -and (Servicio $V) -eq 'Running'); Vale 'con su ID' ((IdDe $Viejo) -eq $Mio); Vale 'el nuevo anda' ((Servicio $App) -eq 'Running')
    Vale 'lo anota, una sola vez' (@((Registro) -like '*carpeta con otras cosas*').Count -eq 1) ((Registro) -join ' | ')
}
elseif ($Parte -eq 'dos') { Espera; Queda 'C:\Program Files\RustDesk'; Vale 'ni el de 32 bits' (-not (Test-Path "C:\Program Files (x86)\$V")) }
elseif ($Parte -eq 'ajeno') {
    Espera; Vale 'sigue instalado y andando' ((Test-Path $Viejo) -and (Servicio $V) -eq 'Running'); Vale 'con su ID' ((IdDe $Viejo) -eq $Mio)
    Vale 'lo anota' ([bool]((Registro) -like '*no es nuestro*')) ((Registro) -join ' | '); Vale 'el nuevo no cambió de ID' ((IdDe $Nuevo) -eq $i2)
    Tarea; Espera; Vale 'lo anota una sola vez' (@((Registro) -like '*no es nuestro*').Count -eq 1)
}
else {
    Espera; Vale 'sigue el viejo, andando' ((Test-Path $Viejo) -and (Servicio $V) -eq 'Running') (Servicio $V); Vale 'con su ID' ((IdDe $Viejo) -eq $Mio)
    Vale 'arranca solo al encender' ((Get-Service $V).StartType -eq 'Automatic') (Get-Service $V).StartType
    Vale 'lo anota' ([bool]((Registro) -like '*sigue andando el viejo*'))
    "== Arreglado, a la vuelta siguiente sale bien"
    Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$App" ImagePath $bien; Tarea; Espera; Queda $De
}
"== Registro"; Registro | ForEach-Object { "  $_" }
if ($malas) { throw "$malas pruebas mal" }; 'todo bien'; exit 0
