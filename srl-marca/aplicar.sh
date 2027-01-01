#!/bin/bash
# =============================================================================
# Receta de la marca «Soporte Remoto Factupos» sobre un RustDesk OFICIAL limpio
# (#2942, 18-oct-2026). Es EL procedimiento: cuando sale una versión nueva de RustDesk,
# no se pasan cambios a mano — se baja el código oficial de esa versión y se corre esto.
#
# Uso:  srl-marca/aplicar.sh <carpeta del código oficial, CON submódulos>
#
# 🔑 Cada cambio exige encontrar su punto EXACTAMENTE una vez. Si RustDesk movió o cambió
#    algo, la receta SE FRENA con «❌ RECETA: …» (no compila algo a medias). Se arregla
#    acá y se vuelve a correr.
# 🔑 APP_NAME NO SE CAMBIA NUNCA: de él dependen la carpeta de configuración y, con eso,
#    el ID y la clave de cada PC ya instalada.
# =============================================================================
set -euo pipefail

SRC="${1:?falta la carpeta del código oficial}"
AQUI="$(cd "$(dirname "$0")" && pwd)"

APP_NAME="Soporte Remoto Factupos"
# Nombre que VE la gente (menú de Linux, accesos directos de Windows) — #4061, 1-dic-2026.
# #4201 (6-dic): también el título de la ventana y el nombre en «Agregar o quitar programas».
# Es solo la etiqueta: APP_NAME, el .exe y el nombre del producto MSI (de él sale el UpgradeCode) NO cambian.
NOMBRE_VISIBLE="FactuPOS Soporte"
SERVIDOR="remote.factupos.com"
LLAVE="Ka3nu6yPqf05OpwXeaMx6DqA7JKAXKl5oC58TKyf1WI="
WEB="https://soportereal.com"
POWERED="Powered by FactuPOS"

fallo() { echo "❌ RECETA: $*" >&2; exit 1; }
ok()    { echo "  ✓ $*"; }

# reemplazar <archivo> <regex python> <reemplazo> <descripción>  (exactamente 1 coincidencia)
reemplazar() {
    python3 - "$1" "$2" "$3" "$4" <<'PY' || exit 1
import re, sys
ruta, patron, nuevo, que = sys.argv[1:5]
s = open(ruta, encoding="utf-8").read()
n = len(re.findall(patron, s, flags=re.M))
if n != 1:
    sys.stderr.write("❌ RECETA: %s — se esperaba 1 coincidencia en %s y hay %d\n" % (que, ruta, n))
    sys.exit(1)
s = re.sub(patron, lambda m: nuevo, s, count=1, flags=re.M)
open(ruta, "w", encoding="utf-8").write(s)
print("  ✓ " + que)
PY
}

[ -f "$SRC/libs/hbb_common/src/config.rs" ] || fallo "no está libs/hbb_common (¿se bajó sin submódulos?)"

echo "== 1. Servidor, llave y nombre (libs/hbb_common/src/config.rs)"
C="$SRC/libs/hbb_common/src/config.rs"
reemplazar "$C" 'PROD_RENDEZVOUS_SERVER: RwLock<String> = RwLock::new\("[^"]*"\.to_owned\(\)\);' \
    "PROD_RENDEZVOUS_SERVER: RwLock<String> = RwLock::new(\"$SERVIDOR\".to_owned());" "servidor por defecto"
reemplazar "$C" 'pub static ref APP_NAME: RwLock<String> = RwLock::new\("[^"]*"\.to_owned\(\)\);' \
    "pub static ref APP_NAME: RwLock<String> = RwLock::new(\"$APP_NAME\".to_owned());" "nombre de la app"
reemplazar "$C" 'pub const RENDEZVOUS_SERVERS: &\[&str\] = &\[[^\]]*\];' \
    "pub const RENDEZVOUS_SERVERS: &[&str] = &[\"$SERVIDOR\"];" "servidores de encuentro"
reemplazar "$C" 'pub const RS_PUB_KEY: &str = "[^"]*";' \
    "pub const RS_PUB_KEY: &str = \"$LLAVE\";" "llave pública del servidor"

echo "== 1b. Dirección del servicio de cuentas (src/common.rs) — #5019"
# Sin esto la app la deduce como http://…:21114 y, desde internet, el nombre de la computadora no llega a Equipos Remotos.
K="$SRC/src/common.rs"
reemplazar "$K" '^    let s0 = get_custom_rendezvous_server\(custom\);$' "    if custom.is_empty() || custom == \"$SERVIDOR\" {
        return \"https://$SERVIDOR\".to_owned();
    }
    let s0 = get_custom_rendezvous_server(custom);" "servicio de cuentas por https"

echo "== 2. Lanzador de Linux (res/rustdesk.desktop)"
D="$SRC/res/rustdesk.desktop"
reemplazar "$D" '^Name=RustDesk$' "Name=$NOMBRE_VISIBLE" "nombre en el menú"
reemplazar "$D" '^Comment=Remote Desktop$' "Comment=$NOMBRE_VISIBLE" "descripción en el menú"

echo "== 2b. Accesos directos de Windows (res/msi/Package/Language/Package.en-us.wxl) — #4061"
W="$SRC/res/msi/Package/Language/Package.en-us.wxl"
reemplazar "$W" '<String Id="SC_Client" Value="RustDesk" />' "<String Id=\"SC_Client\" Value=\"$NOMBRE_VISIBLE\" />" "nombre del acceso directo"
reemplazar "$W" '<String Id="SC_Client_Desc" Value="Start RustDesk\." />' "<String Id=\"SC_Client_Desc\" Value=\"Abrir $NOMBRE_VISIBLE.\" />" "descripción del acceso directo"
reemplazar "$W" '<String Id="SC_Client_Tray" Value="RustDesk Tray" />' "<String Id=\"SC_Client_Tray\" Value=\"$NOMBRE_VISIBLE (bandeja)\" />" "acceso de inicio (bandeja)"

echo "== 2b2. Instalador en español (srl-marca/instalador) — #4461"
python3 "$AQUI/instalador/espanol.py" "$SRC/res/msi/Package/Language" || exit 1

echo "== 2c. Nombre en «Agregar o quitar programas» de Windows (res/msi/Package) — #4201"
# Desde 1.5.x la lista de programas toma el NOMBRE DEL PAQUETE MSI (registro nativo). Se cambia solo ese Name:
# $(var.Product) sigue siendo APP_NAME (de él salen el .exe, el servicio, las carpetas y el UpgradeCode), y la
# impresora virtual se sigue nombrando con APP_NAME (si usara el nombre nuevo, al desinstalar quedaría la vieja).
# FactuPOS Apps de Windows lo detecta con los DOS nombres (descarga/catalogo.php).
P="$SRC/res/msi/Package/Package.wxs"
reemplazar "$P" '<Package Name="\$\(var\.Product\)"' "<Package Name=\"$NOMBRE_VISIBLE\"" "nombre en la lista de programas"
RW="$SRC/res/msi/Package/Components/RustDesk.wxs"
reemplazar "$RW" 'Property="InstallPrinter" Value="\[ProductName\]\|' 'Property="InstallPrinter" Value="$(var.Product)|' "impresora (instalar) con el nombre interno"
reemplazar "$RW" 'Property="UninstallPrinter" Value="\[ProductName\]"' 'Property="UninstallPrinter" Value="$(var.Product)"' "impresora (quitar) con el nombre interno"

echo "== 2d. FactuPOS Actualización dentro del .msi (srl-marca/actualizacion) — #4461"
# El .exe lo compila el trabajo «windows» y entra solo, con lo demás de la carpeta. Acá: ponerlo al instalar y quitarlo al
# desinstalar de verdad (no al cambiar de versión). Si falla, Soporte se instala igual.
ACT='ExeCommand="&quot;[INSTALLFOLDER_INNER]FactuPOS-Actualizacion.exe&quot;'
reemplazar "$RW" '^\t\t<InstallExecuteSequence>$' "		<CustomAction Id=\"FactuposActualizacionPoner\" Directory=\"INSTALLFOLDER_INNER\" $ACT --instalar\" Execute=\"deferred\" Impersonate=\"no\" Return=\"ignore\" />
		<CustomAction Id=\"FactuposActualizacionQuitar\" Directory=\"INSTALLFOLDER_INNER\" $ACT --desinstalar\" Execute=\"deferred\" Impersonate=\"no\" Return=\"ignore\" />
		<InstallExecuteSequence>
			<Custom Action=\"FactuposActualizacionPoner\" Before=\"InstallFinalize\" Condition=\"NOT (Installed AND REMOVE AND NOT UPGRADINGPRODUCTCODE)\" />
			<Custom Action=\"FactuposActualizacionQuitar\" Before=\"RemoveFiles\" Condition=\"REMOVE=&quot;ALL&quot; AND NOT UPGRADINGPRODUCTCODE\" />" "actualizador en el instalador"

echo "== 2e. «Firmado por Soporte Real» en Acerca de (flutter/lib/desktop/pages/desktop_setting_page.dart) — #4461"
# Lo contesta el actualizador, que ya sabe leer la firma de Windows. Sin él (Linux) no se muestra nada.
S="$SRC/flutter/lib/desktop/pages/desktop_setting_page.dart"
reemplazar "$S" '^class _About extends StatefulWidget \{$' "/// true = Windows da por válida nuestra firma en este programa; null = no se pudo saber.
final Future<bool?> _firmaSoporteReal = () async {
  try {
    final exe = File(
        '\${File(Platform.resolvedExecutable).parent.path}\\\\FactuPOS-Actualizacion.exe');
    if (!isWindows || !await exe.exists()) return null;
    final r = await Process.run(exe.path, ['--firma'])
        .timeout(const Duration(seconds: 15));
    return r.exitCode == 0;
  } catch (_) {
    return null;
  }
}();

class _About extends StatefulWidget {" "lectura de la firma"
reemplazar "$S" "^( +child: Text\\('\\\$\\{translate\\('Build Date'\\)\\}: \\\$buildDate'\\)\n +\\.marginSymmetric\\(vertical: 4\\.0\\)\\),)$" "                  child: Text('\${translate('Build Date')}: \$buildDate')
                      .marginSymmetric(vertical: 4.0)),
              FutureBuilder<bool?>(
                  future: _firmaSoporteReal,
                  builder: (context, f) => f.data == null
                      ? const SizedBox.shrink()
                      : SelectionArea(
                          child: Text(f.data!
                                  ? 'Firmado por Soporte Real'
                                  : 'Sin firma válida')
                              .marginSymmetric(vertical: 4.0))),"  "firma en Acerca de"
grep -q "^import 'dart:io';" "$S" || fallo "desktop_setting_page.dart ya no importa dart:io (hace falta para leer la firma)"

echo "== 2f. No tocar una carpeta que tenga cosas ajenas (srl-marca/instalador/proteger.py) — #4461"
python3 "$AQUI/instalador/proteger.py" "$SRC/res/msi" || exit 1

echo "== 2g. El ícono del escritorio se pone siempre al actualizar (res/msi/Package/Fragments/ShortcutProperties.wxs) — #4461"
# RustDesk recuerda si la vez anterior quedó sin ícono y lo repite. Sin esta línea arranca siempre marcado; a mano se puede desmarcar.
reemplazar "$SRC/res/msi/Package/Fragments/ShortcutProperties.wxs" '^[ \t]*<SetProperty Id="DESKTOPSHORTCUTS" Value="" [^\n]*/>\r?\n' "" "ícono del escritorio"

echo "== 3. «Powered by» (flutter/lib/common.dart)"
F="$SRC/flutter/lib/common.dart"
reemplazar "$F" "launchUrl\(Uri\.parse\('https://rustdesk\.com'\)\);" "launchUrl(Uri.parse('$WEB'));" "enlace del pie"
reemplazar "$F" 'translate\("powered_by_me"\),' "\"$POWERED\"," "texto del pie"
# Título de la ventana (#4201): getWindowName() usaba APP_NAME; se cambia solo lo que se ve.
reemplazar "$F" '^(String getWindowName\(\{WindowType\? overrideType\}\) \{\n  final name = )bind\.mainGetAppNameSync\(\);' \
    "String getWindowName({WindowType? overrideType}) {
  final name = '$NOMBRE_VISIBLE';" "título de la ventana"
grep -q "assets/logo.png" "$F" || fallo "common.dart ya no carga assets/logo.png: revisar cómo se pone el logo"

echo "== 4. Logo e íconos"
( cd "$AQUI/archivos" && find . -type f ) | while read -r f; do
    dst="$SRC/${f#./}"
    [ -d "$(dirname "$dst")" ] || fallo "no existe la carpeta de $f en el código oficial"
    cp -f "$AQUI/archivos/${f#./}" "$dst"
    ok "${f#./}"
done
grep -qE '^\s+- assets/$' "$SRC/flutter/pubspec.yaml" || fallo "pubspec.yaml ya no incluye la carpeta assets/ (el logo no entraría)"

echo "== 5. Comprobación final"
grep -q "\"$SERVIDOR\"" "$C" && grep -q "$LLAVE" "$C" && grep -q "\"$APP_NAME\"" "$C" || fallo "config.rs no quedó con la marca"
grep -q "return \"https://$SERVIDOR\".to_owned();" "$K" || fallo "common.rs no quedó con el servicio de cuentas por https"
grep -q "^Name=$NOMBRE_VISIBLE$" "$D" || fallo "el lanzador no quedó con el nombre"
grep -q "Value=\"$NOMBRE_VISIBLE\"" "$W" || fallo "los accesos directos de Windows no quedaron con el nombre"
grep -q "<Package Name=\"$NOMBRE_VISIBLE\"" "$P" || fallo "la lista de programas no quedó con el nombre"
! grep -q "\[ProductName\]" "$RW" || fallo "queda un [ProductName] en RustDesk.wxs (la impresora cambiaría de nombre)"
grep -q "final name = '$NOMBRE_VISIBLE';" "$F" || fallo "el título de la ventana no quedó con el nombre"
grep -q "$POWERED" "$F" || fallo "el pie no quedó con «$POWERED»"
ok "marca aplicada: $NOMBRE_VISIBLE ($APP_NAME) · $SERVIDOR"
