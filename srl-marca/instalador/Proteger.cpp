// #4461 — No tocar una carpeta que tenga cosas que no son del Soporte (por ejemplo, la configuración de FactuPOS Print).
// Las versiones 1.4.6 y anteriores vacían su carpeta entera al quitarse, y al actualizar corre justamente ese instalador VIEJO,
// ya puesto en la computadora: por eso se frena antes de empezar. De la 1.5.0 en adelante ya no la vacían y usan carpeta propia.
// proteger.py lo mete en CustomActions.cpp.
static bool EsUno(LPCWSTR n, std::initializer_list<LPCWSTR> de)
{
    for (LPCWSTR x : de) if (lstrcmpiW(n, x) == 0) return true;
    return false;
}

// Lo primero de la carpeta que no es del Soporte; vacío = todo es suyo, o la carpeta no existe.
static std::wstring CosaAjena(std::wstring carpeta)
{
    while (!carpeta.empty() && (carpeta.back() == L'\\' || carpeta.back() == L' ')) carpeta.pop_back();
    if (carpeta.empty()) return L"";
    WIN32_FIND_DATAW d;
    HANDLE h = FindFirstFileW((carpeta + L"\\*").c_str(), &d);
    if (h == INVALID_HANDLE_VALUE)
    {
        DWORD e = GetLastError();
        return e == ERROR_FILE_NOT_FOUND || e == ERROR_PATH_NOT_FOUND ? L"" : L"algo que no se pudo leer";
    }
    std::wstring r;
    do
    {
        LPCWSTR n = d.cFileName;
        if (EsUno(n, { L".", L".." })) continue;
        bool suyo;
        if (d.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) suyo = false;
        else if (d.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
            suyo = EsUno(n, { L"drivers", L"usbmmidd_v2" }) || (EsUno(n, { L"data" }) && PathIsDirectoryW((carpeta + L"\\data\\flutter_assets").c_str()));
        else
            suyo = EsUno(n, { L"Soporte Remoto Factupos.exe", L"RuntimeBroker_rustdesk.exe", L"FactuPOS-Actualizacion.exe",
                              L"Uninstall Soporte Remoto Factupos.lnk", L"desktop.ini", L"Thumbs.db", L"custom_.txt", L"custom.txt" })
                || PathMatchSpecW(n, L"*.dll") || PathMatchSpecW(n, L"*.viejo");
        if (!suyo) r = n;
    } while (r.empty() && FindNextFileW(h, &d));
    DWORD e = GetLastError();
    FindClose(h);
    if (r.empty() && e != ERROR_NO_MORE_FILES) r = L"algo que no se pudo leer";
    return r;
}

// Corre antes de quitar o parar nada: si frena, la computadora queda como estaba.
UINT __stdcall ProtegerCarpeta(__in MSIHANDLE hInstall)
{
    HRESULT hr = WcaInitialize(hInstall, "ProtegerCarpeta");
    if (FAILED(hr)) return WcaFinalize(ERROR_INSTALL_FAILURE);
    for (LPCWSTR p : { L"INSTALLFOLDER_INNER", L"FACTUPOS_CARPETA_ANTES" })   // donde va el nuevo y donde está el de ahora
    {
        LPWSTR v = NULL;
        hr = WcaGetProperty(p, &v);
        std::wstring c = SUCCEEDED(hr) && v ? v : L"";
        ReleaseStr(v);
        if (FAILED(hr)) return WcaFinalize(ERROR_INSTALL_FAILURE);
        std::wstring otra = CosaAjena(c);
        if (otra.empty()) continue;
        WcaLog(LOGMSG_STANDARD, "ProtegerCarpeta: %ls tiene %ls", c.c_str(), otra.c_str());
        std::wstring t = L"No se instal\u00F3 nada. La carpeta " + c + L" tiene cosas que no son de FactuPOS Soporte (por ejemplo, " + otra
            + L") y se podr\u00EDan perder. Llame a Soporte Real: 2229-0303.";
        PMSIHANDLE m = MsiCreateRecord(1);
        MsiRecordSetStringW(m, 0, L"[1]");
        MsiRecordSetStringW(m, 1, t.c_str());
        MsiProcessMessage(hInstall, INSTALLMESSAGE(INSTALLMESSAGE_ERROR | MB_OK | MB_ICONWARNING), m);
        return WcaFinalize(ERROR_INSTALL_FAILURE);
    }
    return WcaFinalize(ERROR_SUCCESS);
}

