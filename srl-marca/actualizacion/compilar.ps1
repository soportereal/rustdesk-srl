# Compila FactuPOS-Actualizacion.exe (#5019, #4461). csc viene con Windows: un solo .exe que corre igual en 32 y 64 bits.
param([Parameter(Mandatory)][string]$Salida)
& "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:winexe /platform:anycpu /optimize+ "/out:$Salida" /r:System.Management.dll /r:System.ServiceProcess.dll /r:System.Web.Extensions.dll /r:System.Core.dll "$PSScriptRoot\Actualizacion.cs" "$PSScriptRoot\Limpieza.cs"
if ($LASTEXITCODE) { throw 'csc' }
