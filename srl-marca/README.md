# Marca «Soporte Remoto Factupos» (#2942)

Cómo se arma nuestro RustDesk a partir de **cualquier versión oficial**, sin pasar cambios a mano.

| Qué | Dónde |
|---|---|
| La receta (servidor, llave, nombre, lanzador, «Powered by FactuPOS», logo e íconos) | `srl-marca/aplicar.sh` |
| Logo e íconos que se copian encima del código oficial | `srl-marca/archivos/` (mismas rutas que en RustDesk) |
| La compilación (Linux .deb + Windows .msi) | `.github/workflows/actualizar-srl.yml` — *Run workflow* con la versión, ej. `1.5.0` |
| Quién la dispara solo | el vigía del servidor .11 (ver memoria `panel-bluetooth-y-actualiza-apps-2942`) |

## Reglas

- **`APP_NAME` no se cambia nunca**: de él depende la carpeta de configuración → el ID y la clave de cada PC.
- **Lo que ve la gente es `NOMBRE_VISIBLE` = «FactuPOS Soporte»** (#4061): menú de Linux y accesos directos de Windows.
  El producto MSI sigue «Soporte Remoto Factupos»: el `UpgradeCode` sale de ese nombre y cambiarlo instalaría un 2º programa.
- Ícono (#4061): identidad de la familia FactuPOS (logo FactuPOS APROBADO 1-dic: el original en cubo parejo, plano, cinta de 2 mm) = fondo NEGRO con resplandor + dibujo y letras 3D del color propio + logo FactuPOS 3D arriba
  a la izquierda + nombre abajo. Soporte = auricular ÁMBAR y «SOPORTE». Fuente y generador:
  `/var/www/_proyectos/apps/android/factupos-soporteremoto/icono/` (`generar_icono.py soporte <carpeta>`).
- Si RustDesk cambia algo que la receta toca, `aplicar.sh` **se frena** con `❌ RECETA: …`. Se ajusta el
  patrón en `aplicar.sh` y se vuelve a correr. Nunca se compila a medias.
- Las versiones de Flutter / Rust / vcpkg / generador del puente salen del propio RustDesk oficial.
- Android sigue por `flutter-build.yml` / `flutter-nightly.yml` (todavía no pasa por la receta).
- `build-srl.yml` (el proceso viejo, código 1.4.6 dentro de este repo) quedó solo a mano.

Probar la receta en local: bajar `rustdesk/rustdesk` con `--recurse-submodules` en el tag y
`bash srl-marca/aplicar.sh <carpeta>`. Sobre la 1.4.6 reproduce byte a byte lo que había en este repo.
