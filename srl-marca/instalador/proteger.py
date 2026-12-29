# Mete Proteger.cpp en el instalador de Windows (#4461). Uso: proteger.py <res/msi>. Frena si RustDesk cambió algo de esto.
import sys
from pathlib import Path
D = Path(sys.argv[1])

def cambiar(archivo, *pares):
    f = D / archivo
    s = f.read_bytes().decode("utf-8")
    fin = "\r\n" if "\r\n" in s else "\n"
    s = s.replace("\r\n", "\n")
    for viejo, nuevo in pares:
        if s.count(viejo) != 1:
            sys.exit(f"❌ RECETA: {archivo}: «{viejo.strip()[:60]}» aparece {s.count(viejo)} veces")
        s = s.replace(viejo, nuevo)
    f.write_bytes(s.replace("\n", fin).encode("utf-8"))

cpp = Path(__file__).with_name("Proteger.cpp").read_text(encoding="utf-8")
antes = "// See `Package.wxs` for the sequence of this custom action.\n"
cambiar("CustomActions/CustomActions.cpp",
    ("#include <shlwapi.h>\n", "#include <shlwapi.h>\n#include <string>\n#include <initializer_list>\n"),
    (antes, cpp + antes))
cambiar("CustomActions/CustomActions.def", ("    RemoveRuntimeGeneratedFiles\n", "    RemoveRuntimeGeneratedFiles\n    ProtegerCarpeta\n"))
marca = '\t\t<CustomAction Id="RemoveRuntimeGeneratedFiles" '
cambiar("Package/Fragments/CustomActions.wxs", (marca,
    '\t\t<CustomAction Id="ProtegerCarpeta" DllEntry="ProtegerCarpeta" Impersonate="yes" Execute="immediate" Return="check" BinaryRef="Custom_Actions_Dll"/>\n' + marca))
accion = '\t\t\t<Custom Action="RemoveRuntimeGeneratedFiles" Before="RemoveFiles" '
param = '\t\t<CustomAction Id="RemoveRuntimeGeneratedFiles.SetParam" '
cambiar("Package/Components/RustDesk.wxs",
    (param, '\t\t<Property Id="FACTUPOS_CARPETA_ANTES">\n\t\t\t<RegistrySearch Id="FactuposCarpetaAntes" Root="HKCR" Key="$(var.RegKeyRoot)" Name="INSTALLFOLDER" Type="raw" />\n\t\t</Property>\n' + param),
    (accion, '\t\t\t<Custom Action="ProtegerCarpeta" After="CostFinalize" Condition="NOT (REMOVE=&quot;ALL&quot;)" />\n' + accion))
print("  ✓ no se toca una carpeta con cosas ajenas")
