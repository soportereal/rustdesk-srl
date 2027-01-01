# #4461 — al actualizar, el ícono del escritorio queda siempre, aunque la versión anterior se haya puesto sin él. Nada sale a la calle.
param([Parameter(Mandatory)][string]$Msi, [Parameter(Mandatory)][string]$Viejo)   # $Viejo = nuestro 1.4.6
$ErrorActionPreference = 'Stop'; $W = "$env:RUNNER_TEMP\ic"; New-Item -ItemType Directory -Force $W | Out-Null; $malas = 0
function Vale([string]$que, [bool]$ok, $dato = '') { if ($ok) { "  OK   $que" } else { $script:malas++; "  MAL  $que  [$dato]" } }
function Msi([string]$a) { (Start-Process msiexec "$a /passive /norestart /l*v `"$W\ultimo.log`"" -Wait -PassThru).ExitCode }
function Iconos { @(Get-ChildItem "$env:PUBLIC\Desktop", "$env:USERPROFILE\Desktop" -Filter *.lnk -ErrorAction SilentlyContinue | Where-Object Name -match 'Soporte') }
Invoke-WebRequest 'https://soportereal.com/software/factupos-app/windows/Factupos-SoporteRemoto.msi' -OutFile "$W\publicado.msi"
Add-Content "$env:windir\System32\drivers\etc\hosts" "`n127.0.0.1 soportereal.com`n127.0.0.1 remote.factupos.com`n127.0.0.1 api.rustdesk.com`n127.0.0.1 rs-ny.rustdesk.com"; ipconfig /flushdns | Out-Null
foreach ($v in @{ n = '1.4.6'; f = $Viejo }, @{ n = 'el publicado'; f = "$W\publicado.msi" }) {
    "== $($v.n) puesto sin ícono"
    $r = Msi "/i `"$($v.f)`" CREATEDESKTOPSHORTCUTS=0"; Start-Sleep 12; Vale 'queda sin ícono' ($r -in 0, 3010 -and (Iconos).Count -eq 0) "$r · $((Iconos).Name)"
    $r = Msi "/i `"$Msi`""; Start-Sleep 12; Vale 'al actualizar, hay uno' ($r -in 0, 3010 -and (Iconos).Count -eq 1) "$r · $((Iconos).Name -join ', ')"; "  $((Iconos).FullName)"
    Msi "/x `"$Msi`"" | Out-Null; Vale 'y al quitarlo se va' ((Iconos).Count -eq 0)
}
"== Con ícono, pero alguien lo borró"
$r = Msi "/i `"$Viejo`""; Start-Sleep 12; Vale 'el viejo lo pone' ((Iconos).Count -eq 1) "$r"; Iconos | Remove-Item -Force
$r = Msi "/i `"$Msi`""; Start-Sleep 12; Vale 'vuelve' ($r -in 0, 3010 -and (Iconos).Count -eq 1) "$r · $((Iconos).Name -join ', ')"
if ($malas) { throw "$malas pruebas mal" }; 'todo bien'; exit 0
