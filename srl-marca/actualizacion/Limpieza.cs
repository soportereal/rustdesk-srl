// #5019 — Que quede UN solo Soporte: el nuevo, con el ID del viejo. La corre la tarea del sistema apenas termina el instalador
// (Windows no deja quitar un programa mientras otro se instala) y, si queda a medias, cada hora.
// El viejo no se borra hasta que el nuevo contesta su mismo ID. El paso en que va queda en disco: aguanta un corte de luz.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Management;
using System.Security.AccessControl;
using System.Security.Principal;
using System.ServiceProcess;
using System.Threading;
using Microsoft.Win32;

static partial class Actualizacion
{
    const string Servidor = "remote.factupos.com";
    const string Comun = "RustDesk";                               // el programa común: es nuestro solo si apunta a nuestro servidor
    static readonly string[] Anteriores = { "Soporte Remoto SRL", "SoporteReal", "Soporte Real", "RusDeskSRL", "RusDesKSRL", "RuskDesk-SRL", "Factupos_Remote_Desktop" };
    static string Pase { get { return Path.Combine(Carpeta, "pase"); } }   // copia de la configuración; solo administradores
    static string Paso { get { return Path.Combine(Carpeta, "paso.txt"); } }
    static string Fallas { get { return Path.Combine(Carpeta, "fallas.txt"); } }

    class Viejo
    {
        public string Nombre, Carpeta, Clave; public bool Nativa, EsMsi;
        public string Exe { get { return Path.Combine(Carpeta, Nombre + ".exe"); } }
        public bool MismoNombre { get { return Igual(Nombre, App); } }
    }

    static bool Igual(string a, string b) { return string.Equals(a, b, StringComparison.OrdinalIgnoreCase); }
    static string Llano(string c) { return string.IsNullOrWhiteSpace(c) ? "" : Path.GetFullPath(c.Trim().Trim('"')).TrimEnd('\\'); }

    static void Limpiar()
    {
        if (!WindowsIdentity.GetCurrent().IsSystem) return;        // el ID del servicio solo lo lee bien el sistema
        var s = Instalada();
        if (s == null) return;
        EsperarMsi();
        s = Instalada();
        if (s == null) return;
        string[] paso = File.Exists(Paso) ? File.ReadAllText(Paso).Trim().Split('|') : new string[0];   // paso|nombre|ID
        if (paso.Length != 3) paso = null;
        var v = Buscar(s, paso != null && paso[0] == "quitando");
        if (v.Count == 0 && paso == null) return;
        if (File.Exists(Fallas) && File.ReadAllText(Fallas).Trim() == s.Version + "|3") return;
        foreach (var x in v) LibreDe(x.Nombre);
        Libre();

        string id = paso != null ? paso[2] : "";
        if (paso == null || paso[0] == "pasando")
        {
            var otros = v.Where(x => !x.MismoNombre).ToList();     // con el mismo nombre ya comparten configuración: no hay ID que pasar
            if (otros.Count > 0)
            {
                Viejo de = paso != null ? otros.FirstOrDefault(x => Igual(x.Nombre, paso[1])) : null;
                bool seguia = de != null;
                if (!seguia)
                {
                    if (otros.All(x => x.Carpeta == "")) throw new Parar("hay un renglón viejo en Windows sin su programa: no se toca");
                    de = otros.Where(x => x.Carpeta != "").OrderByDescending(x => Anda(x.Nombre)).ThenByDescending(x => Tocada(x.Nombre)).First();
                    id = IdDe(de.Exe);
                    if (id == "") throw new Parar("no se pudo leer el ID de «" + de.Nombre + "»: no se toca");
                    foreach (var x in otros.Where(x => x != de && x.Carpeta != "")) Anotar("había otro Soporte: «" + x.Nombre + "», ID " + IdDe(x.Exe));
                }
                Pasar(s, de, id, seguia);
            }
            else id = IdDe(Path.Combine(s.Carpeta, App + ".exe"));
            if (id == "") throw new Parar("el nuevo no contesta su ID: no se quita nada");
            Escribir(Paso, "quitando||" + id);
        }
        foreach (var x in v) Quitar(x);
        string mal = Quedo(s.Version, id);
        var quedan = Buscar(s, true);
        if (mal != null) throw new Parar("se quitó el viejo, pero el nuevo: " + mal);
        if (quedan.Count > 0) throw new Parar("todavía queda «" + quedan[0].Nombre + "» en " + quedan[0].Carpeta);
        File.Delete(Paso); File.Delete(Fallas);
        if (Directory.Exists(Pase)) Directory.Delete(Pase, true);
        Anotar("quedó un solo Soporte: " + s.Version + ", ID " + id);
    }

    // ── Buscar ──
    /** Registro de 64 y de 32 bits, servicios y Archivos de programa. Solo lo que de verdad es nuestro. */
    /** quitando = ya se sabe que el común era nuestro: se busca también lo que quedó a medias. */
    static List<Viejo> Buscar(Soporte nuevo, bool quitando)
    {
        var r = new List<Viejo>(); var conOtros = new List<string>(); var paquetes = new List<Viejo>();   // un .msi no siempre dice en qué carpeta está
        var nombres = Anteriores.Concat(new[] { App, Comun }).ToArray();
        string aca = Llano(nuevo.Carpeta);
        Action<string, string, string, bool, bool> suma = (nombre, carpeta, clave, nativa, msi) =>
        {
            carpeta = Llano(carpeta);
            if (carpeta == "" || Igual(carpeta, aca) || !File.Exists(Path.Combine(carpeta, nombre + ".exe"))) return;
            if (Path.GetPathRoot(carpeta).TrimEnd('\\') == carpeta) return;
            var ya = r.FirstOrDefault(x => Igual(x.Carpeta, carpeta));
            if (ya != null) { if (ya.Clave == null || msi) { ya.Clave = clave ?? ya.Clave; ya.Nativa = nativa; ya.EsMsi = msi; } return; }
            if (Igual(nombre, Comun) && !ApuntaAca(nombre)) { Ajeno("hay un RustDesk que no es nuestro en " + carpeta + ": no se toca"); return; }
            string otra = DeMas(carpeta, nombre);
            if (otra != null) { conOtros.Add(nombre); Ajeno("«" + nombre + "» está en una carpeta con otras cosas (" + carpeta + ", por ejemplo " + otra + "): no se toca, hay que quitarlo a mano"); return; }
            r.Add(new Viejo { Nombre = nombre, Carpeta = carpeta, Clave = clave, Nativa = nativa, EsMsi = msi });
        };
        foreach (bool nativa in Environment.Is64BitOperatingSystem ? new[] { true, false } : new[] { true })
            using (var k = Vista(nativa).OpenSubKey(Desinstalar_))
                foreach (var n in k == null ? new string[0] : k.GetSubKeyNames())
                    using (var c = k.OpenSubKey(n))
                    {
                        if (c == null || Igual(n, nuevo.Codigo)) continue;
                        string visto = c.GetValue("DisplayName") as string;
                        string nombre = nombres.FirstOrDefault(x => Igual(x, n) || Igual(x, visto)) ?? (Igual(visto, "FactuPOS Soporte") ? App : null);
                        if (nombre == null) continue;
                        bool msi = c.GetValue("WindowsInstaller") is int && (int)c.GetValue("WindowsInstaller") == 1 && n.StartsWith("{");
                        if (msi && Igual(nombre, App)) continue;         // de esos se encarga el instalador: es el mismo producto
                        if (msi) { paquetes.Add(new Viejo { Nombre = nombre, Clave = n, Nativa = nativa, EsMsi = true, Carpeta = "" }); continue; }
                        string donde = c.GetValue("InstallLocation") as string;
                        if (string.IsNullOrWhiteSpace(donde)) donde = DelExe(c.GetValue("DisplayIcon") as string);
                        if (string.IsNullOrWhiteSpace(donde)) foreach (var p in Programas()) suma(nombre, Path.Combine(p, nombre), n, nativa, msi);
                        else suma(nombre, donde, n, nativa, msi);
                    }
        foreach (var n in nombres)
        {
            suma(n, DelExe(Servicio(n)), null, true, false);
            foreach (var p in Programas()) suma(n, Path.Combine(p, n), null, true, false);
        }
        foreach (var q in paquetes)
        {
            string donde = Llano(Producto(q.Clave, "InstallLocation"));
            var suyo = r.FirstOrDefault(x => Igual(x.Nombre, q.Nombre) && !x.EsMsi && (donde == "" || Igual(x.Carpeta, donde)));
            if (suyo != null) { suyo.Clave = q.Clave; suyo.Nativa = q.Nativa; suyo.EsMsi = true; }
            else if ((!Igual(q.Nombre, Comun) || quitando) && (donde == "" || !Directory.Exists(donde))) r.Add(q);  // quedó solo su renglón en Windows
        }
        // el servicio, los íconos y el renglón van por nombre: si uno se queda, no se toca ninguno que se llame igual
        r.RemoveAll(x => conOtros.Any(n => Igual(n, x.Nombre)));
        return r;
    }

    /** Lo que se quita es la carpeta entera (el desinstalador del .msi también la vacía): tiene que haber solo cosas del programa, se llame
        como se llame (#4461: ahí puede estar la configuración de la impresora). Devuelve la primera que no lo es; null = es suya.
        La misma lista está en instalador/Proteger.cpp. */
    static string DeMas(string carpeta, string nombre)
    {
        try
        {
            foreach (var d in new[] { carpeta }.Concat(Directory.GetDirectories(carpeta, "*", SearchOption.AllDirectories)))
                if ((File.GetAttributes(d) & FileAttributes.ReparsePoint) != 0) return Path.GetFileName(d);
            foreach (var d in Directory.GetDirectories(carpeta))
            {
                string n = Path.GetFileName(d);
                if (!(Igual(n, "data") && Directory.Exists(Path.Combine(d, "flutter_assets"))) && !Igual(n, "drivers") && !Igual(n, "usbmmidd_v2")) return n;
            }
            foreach (var f in Directory.GetFiles(carpeta))
            {
                string n = Path.GetFileName(f);
                if (!Igual(n, nombre + ".exe") && !Igual(n, "RuntimeBroker_rustdesk.exe") && !Igual(n, "FactuPOS-Actualizacion.exe") && !Igual(n, "Uninstall " + nombre + ".lnk") && !Igual(n, "desktop.ini") && !Igual(n, "Thumbs.db")
                    && !Igual(n, "custom_.txt") && !Igual(n, "custom.txt")   // las opciones con que se armó SoporteReal
                    && !Igual(Path.GetExtension(n), ".dll") && !Igual(Path.GetExtension(n), ".viejo")) return n;
            }
            return null;
        }
        catch (IOException) { return "algo que no se pudo leer"; }
        catch (UnauthorizedAccessException) { return "algo que no se pudo leer"; }
    }

    const string Desinstalar_ = @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall";

    static IEnumerable<string> Programas()
    {
        return new[] { Environment.GetEnvironmentVariable("ProgramW6432"), Environment.GetEnvironmentVariable("ProgramFiles"), Environment.GetEnvironmentVariable("ProgramFiles(x86)") }
            .Where(x => !string.IsNullOrEmpty(x)).Distinct(StringComparer.OrdinalIgnoreCase);
    }

    /** La carpeta de «"C:\x\y.exe" --algo», «C:\x\y.exe,0» o «C:\x y\z.exe». */
    static string DelExe(string t)
    {
        if (string.IsNullOrWhiteSpace(t)) return "";
        int f = t.IndexOf(".exe", StringComparison.OrdinalIgnoreCase);
        if (f < 0) return "";
        try { return Path.GetDirectoryName(t.Substring(0, f + 4).Trim().TrimStart('"')) ?? ""; } catch (ArgumentException) { return ""; }
    }

    static string Servicio(string n)
    {
        using (var k = Vista(true).OpenSubKey(@"SYSTEM\CurrentControlSet\Services\" + n)) return k == null ? "" : k.GetValue("ImagePath") as string ?? "";
    }

    static string Config(string n) { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), @"ServiceProfiles\LocalService\AppData\Roaming", n, "config"); }

    static bool ApuntaAca(string n)
    {
        var d = new List<string> { Config(n) };
        string usuarios = Path.GetDirectoryName((Environment.GetEnvironmentVariable("PUBLIC") ?? @"C:\Users\Public").TrimEnd('\\'));
        try { d.AddRange(Directory.GetDirectories(usuarios).Select(u => Path.Combine(u, @"AppData\Roaming", n, "config"))); } catch (IOException) { }
        foreach (var c in d)
            try { string f = Path.Combine(c, n + "2.toml"); if (File.Exists(f) && File.ReadAllText(f).IndexOf(Servidor, StringComparison.OrdinalIgnoreCase) >= 0) return true; }
            catch (IOException) { } catch (UnauthorizedAccessException) { }
        return false;
    }

    static void Ajeno(string que)
    {
        string f = Path.Combine(Carpeta, "ajeno.txt");             // cada cosa se anota una vez, no cada hora
        if (File.Exists(f) && File.ReadAllLines(f).Contains(que)) return;
        File.AppendAllText(f, que + "\r\n"); Anotar(que);
    }

    static DateTime Tocada(string n) { string f = Path.Combine(Config(n), n + ".toml"); return File.Exists(f) ? File.GetLastWriteTimeUtc(f) : DateTime.MinValue; }

    // ── Pasar el ID ──
    static void Pasar(Soporte s, Viejo de, string id, bool seguia)
    {
        string mia = Config(App), copia = Path.Combine(Pase, "nuevo");
        if (!seguia)
        {
            if (!File.Exists(Path.Combine(Config(de.Nombre), de.Nombre + ".toml"))) throw new Parar("«" + de.Nombre + "» no tiene configuración: no se toca");
            if (Directory.Exists(Pase)) Directory.Delete(Pase, true);
            var solo = new DirectorySecurity(); solo.SetAccessRuleProtection(true, false);
            foreach (var q in new[] { WellKnownSidType.LocalSystemSid, WellKnownSidType.BuiltinAdministratorsSid })
                solo.AddAccessRule(new FileSystemAccessRule(new SecurityIdentifier(q, null), FileSystemRights.FullControl, InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit, PropagationFlags.None, AccessControlType.Allow));
            Directory.CreateDirectory(Pase, solo); Directory.CreateDirectory(copia);
            if (Directory.Exists(mia)) foreach (var f in Directory.GetFiles(mia)) File.Copy(f, Path.Combine(copia, Path.GetFileName(f)));
            Escribir(Paso, "pasando|" + de.Nombre + "|" + id);
        }
        string mal;
        try
        {
            Parar_(App); Parar_(de.Nombre); Arranque(de.Nombre, 3);
            Directory.CreateDirectory(mia);
            foreach (var f in Directory.GetFiles(Config(de.Nombre)))
            {
                string n = Path.GetFileName(f);
                if (n.StartsWith(de.Nombre, StringComparison.OrdinalIgnoreCase) && n.EndsWith(".toml", StringComparison.OrdinalIgnoreCase)) Poner(f, Path.Combine(mia, App + n.Substring(de.Nombre.Length)));
            }
            Arrancar(App);
            mal = Quedo(s.Version, id);
        }
        catch (Exception e) { mal = e.Message; }
        if (mal == null) return;
        try { Parar_(App); } catch (Exception) { }
        foreach (var f in Directory.GetFiles(mia, "*.toml")) File.Delete(f);
        foreach (var f in Directory.GetFiles(copia)) Poner(f, Path.Combine(mia, Path.GetFileName(f)));
        Arranque(de.Nombre, 2); Arrancar(de.Nombre);
        try { Arrancar(App); } catch (Exception) { }
        int van = 0; string antes = File.Exists(Fallas) ? File.ReadAllText(Fallas).Trim() : "";
        if (antes.StartsWith(s.Version + "|")) int.TryParse(antes.Substring(antes.IndexOf('|') + 1), out van);
        Escribir(Fallas, s.Version + "|" + (van + 1)); File.Delete(Paso);
        throw new Parar("no se pudo pasar el ID de «" + de.Nombre + "» (" + mal + "): sigue andando el viejo");
    }

    /** Entero o nada: un corte de luz no deja media configuración. */
    static void Poner(string de, string a)
    {
        string t = a + ".pase"; File.Copy(de, t, true);
        if (File.Exists(a)) File.Replace(t, a, null); else File.Move(t, a);
    }

    static void Escribir(string f, string t)
    {
        using (var s = new FileStream(f + ".t", FileMode.Create)) using (var w = new StreamWriter(s)) { w.Write(t); w.Flush(); s.Flush(true); }
        if (File.Exists(f)) File.Replace(f + ".t", f, null); else File.Move(f + ".t", f);
    }

    // ── Quitar ──
    static void Quitar(Viejo x)
    {
        if (!x.MismoNombre)                                        // con el mismo nombre, su desinstalador se llevaría el servicio nuevo
        {
            if (x.EsMsi)
            {
                int c = Msi("/x " + x.Clave);
                if (c == 1618) throw new Parar("Windows está instalando otra cosa: se espera");
            }
            else try { Correr(x.Exe, "--uninstall", 120); } catch (Exception e) { Anotar("el desinstalador de «" + x.Nombre + "»: " + e.Message); }
            Parar_(x.Nombre);
            if (Servicio(x.Nombre) != "") Correr(Sistema("sc.exe"), "delete \"" + x.Nombre + "\"", 60);
            string publico = Environment.GetEnvironmentVariable("PUBLIC") ?? @"C:\Users\Public", menu = Path.Combine(Environment.GetEnvironmentVariable("ProgramData"), @"Microsoft\Windows\Start Menu\Programs");
            foreach (var f in new[] { Path.Combine(publico, "Desktop", x.Nombre + ".lnk"), Path.Combine(menu, x.Nombre + ".lnk"), Path.Combine(menu, "Startup", x.Nombre + " Tray.lnk") }) File.Delete(f);
            if (Directory.Exists(Path.Combine(menu, x.Nombre))) Directory.Delete(Path.Combine(menu, x.Nombre), true);
        }
        if (x.Carpeta != "") Matar(x.Carpeta);
        if (x.Clave != null && !x.EsMsi) using (var k = Vista(x.Nativa).OpenSubKey(Desinstalar_, true)) k.DeleteSubKeyTree(x.Clave, false);
        if (!x.MismoNombre) foreach (bool nativa in new[] { true, false })   // el renglón que deja además del suyo
                using (var k = Vista(nativa).OpenSubKey(Desinstalar_, true)) if (k != null) k.DeleteSubKeyTree(x.Nombre, false);
        if (x.Carpeta == "" || !Directory.Exists(x.Carpeta)) return;
        foreach (var f in Directory.GetFiles(x.Carpeta, "*", SearchOption.AllDirectories)) { File.SetAttributes(f, FileAttributes.Normal); Borrar(f); }
        try { Directory.Delete(x.Carpeta, true); } catch (IOException) { MoveFileEx(x.Carpeta, null, 4); } catch (UnauthorizedAccessException) { MoveFileEx(x.Carpeta, null, 4); }
    }

    // ── Servicios y programas ──
    static bool Anda(string n) { try { using (var c = new ServiceController(n)) return c.Status == ServiceControllerStatus.Running; } catch (InvalidOperationException) { return false; } }

    static void Parar_(string n)
    {
        try
        {
            using (var c = new ServiceController(n))
                if (c.Status != ServiceControllerStatus.Stopped) { if (c.CanStop) c.Stop(); c.WaitForStatus(ServiceControllerStatus.Stopped, TimeSpan.FromSeconds(40)); }
        }
        catch (InvalidOperationException) { }                      // no hay servicio
        foreach (var p in Process.GetProcessesByName(n)) using (p) try { p.Kill(); p.WaitForExit(10000); } catch (InvalidOperationException) { } catch (System.ComponentModel.Win32Exception) { }
    }

    static void Arrancar(string n)
    {
        using (var c = new ServiceController(n))
        {
            if (c.Status != ServiceControllerStatus.Running) c.Start();
            c.WaitForStatus(ServiceControllerStatus.Running, TimeSpan.FromSeconds(40));
        }
    }

    /** 2 = solo al encender · 3 = a mano */
    static void Arranque(string n, int como) { if (Servicio(n) != "") Correr(Sistema("sc.exe"), "config \"" + n + "\" start= " + (como == 2 ? "auto" : "demand"), 60); }

    static void Matar(string carpeta)
    {
        using (var b = new ManagementObjectSearcher("SELECT ProcessId, ExecutablePath FROM Win32_Process"))
            foreach (ManagementObject p in b.Get())
            {
                string e = p["ExecutablePath"] as string;
                if (e == null || !e.StartsWith(carpeta + "\\", StringComparison.OrdinalIgnoreCase)) continue;
                try { using (var q = Process.GetProcessById(Convert.ToInt32(p["ProcessId"]))) { q.Kill(); q.WaitForExit(10000); } } catch (Exception) { }
            }
    }

    static void LibreDe(string n)
    {
        using (var b = new ManagementObjectSearcher("SELECT CommandLine FROM Win32_Process WHERE Name = '" + n + ".exe'"))
            foreach (ManagementObject p in b.Get())
                if (((p["CommandLine"] as string) ?? "--cm").Contains("--cm")) throw new Parar("hay una sesión abierta en «" + n + "»: se espera");
    }

    /** Hasta 15 minutos a que termine el instalador que nos puso. */
    static void EsperarMsi()
    {
        for (int i = 0; i < 180; i++)
        {
            Mutex m;
            if (!Mutex.TryOpenExisting("Global\\_MSIExecute", out m)) return;
            using (m)
            {
                bool libre; try { libre = m.WaitOne(0); } catch (AbandonedMutexException) { libre = true; }
                if (libre) { m.ReleaseMutex(); return; }
            }
            Thread.Sleep(5000);
        }
        throw new Parar("Windows sigue instalando algo: se espera");
    }
}
