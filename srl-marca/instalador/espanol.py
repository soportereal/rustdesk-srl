# Pasa a español los textos del instalador de Windows (#4461). Uso: espanol.py <res/msi/Package/Language>
# Cada texto tiene que existir una vez; si RustDesk agrega uno nuevo, frena para que no quede en inglés.
import re, shutil, sys
from pathlib import Path
D = Path(sys.argv[1]); N = "FactuPOS Soporte"
PAQUETE = {
    "DowngradeError": "Ya está instalada una versión más nueva de [ProductName].",
    "AR_Comment": N, "F_App": N, "F_App_Desc": f"{N}: programa principal.",
    "SC_Uninstall": f"Desinstalar {N}", "SC_Uninstall_Desc": f"Quita {N} de la computadora.",
    "F_Client": "Programa", "F_Client_Desc": "Las pantallas del programa.",
    "F_LAVFilters": "LAV Filters", "F_LAVFilters_Desc": "Filtros recomendados para audio y video.",
    "SC_Client_Tray_Desc": f"Abrir {N} en la bandeja.",
    "F_Server": "Servicio", "F_Server_Desc": f"El servicio de {N}.",
    "Service_DisplayName": f"Servicio de {N}", "Service_Description": f"Mantiene disponible {N}.",
    "LC_OS": "[ProductName] necesita Windows 7 / 2008 R2 o más nuevo.",
    "LC_ADMIN": "Hay que ser administrador para instalar [ProductName].",
    "AnotherAppDialogTitle": "No se puede instalar.",
    "AnotherAppDialogDescription": "El programa ya está instalado de otra forma. Desinstálelo primero.",
    "MyInstallDirDlgDesktopShortcuts": "Crear icono en el escritorio",
    "MyInstallDirDlgStartMenuShortcuts": "Crear accesos en el menú Inicio",
    "MyInstallDirDlgPrinter": f"Instalar la impresora de {N}",
}
QUEDAN = {"SummaryCodepage", "ProductLanguage", "SC_Client", "SC_Client_Desc", "SC_Client_Tray"}  # número, o ya puestos por aplicar.sh
EXTENSION = {
    "msierrFirewallCannotConnect": "No se puede conectar con el Firewall de Windows. ([2]   [3]   [4]   [5])",
    "WixSchedFirewallExceptionsInstall": "Configurando el Firewall de Windows",
    "WixSchedFirewallExceptionsUninstall": "Configurando el Firewall de Windows",
    "WixRollbackFirewallExceptionsInstall": "Deshaciendo la configuración del Firewall de Windows",
    "WixExecFirewallExceptionsInstall": "Instalando la configuración del Firewall de Windows",
    "WixRollbackFirewallExceptionsUninstall": "Deshaciendo la configuración del Firewall de Windows",
    "WixExecFirewallExceptionsUninstall": "Quitando la configuración del Firewall de Windows",
    "msierrSecureObjectsFailedCreateSD": "No se pudo crear el descriptor de seguridad [3]\\[4], error: [2]",
    "msierrSecureObjectsFailedSet": "No se pudo aplicar el descriptor de seguridad al objeto [3], error: [2]",
    "msierrSecureObjectsUnknownType": "Tipo de objeto desconocido [3], error: [2]",
}
def pasar(archivo, textos, quedan=frozenset()):
    f = D / archivo; s = f.read_text(encoding="utf-8")
    hay = re.findall(r'<String Id="([^"]+)"', s)
    if sorted(hay) != sorted(set(textos) | quedan):
        sys.exit(f"❌ RECETA: los textos de {archivo} cambiaron: {sorted(set(hay) ^ (set(textos) | quedan))}")
    for k, v in textos.items():
        s, n = re.subn(r'(<String Id="%s"[^>]*?Value=")[^"]*(")' % re.escape(k), lambda m: m[1] + v + m[2], s)
        if n != 1: sys.exit(f"❌ RECETA: {archivo}: {k} aparece {n} veces")
    f.write_text(s, encoding="utf-8")
pasar("Package.en-us.wxl", PAQUETE, QUEDAN)
pasar("WixExt_en-us.wxl", EXTENSION)
shutil.copy(Path(__file__).with_name("WixUI_espanol.wxl"), D)
print("  ✓ instalador en español")
