# Estado del proyecto

Versión 0.1.0 · 24-12-2026 · Godot 4.7.2 · rama `main` (repositorio local, nada publicado).

| Fase | Estado |
|---|---|
| Diseño, arquitectura, arte y sonido originales | Hecho |
| Primera versión jugable (§31) | Hecha y probada en PC |
| Expansión inicial: El Centro, 7 carreras, 12 empleos, 9 negocios, 4 viviendas, 4 vehículos | Hecha y probada en PC |
| APK ARM64 firmado y versión de Windows | Generados y verificados |
| **Prueba en un teléfono real** | **Pendiente: nunca se ha ejecutado en Android** |
| Música | Canal preparado, sin pistas |

## Contenido actual
2 sectores y 20 interiores (22 mapas), 12 personajes con rutina semanal, 28 misiones, 38 acontecimientos, 31 asignaturas, 39 objetos, 10 tipos de actividad interactiva (algunas compartidas por varios oficios).

## Cómo continuar
1. `./probar.sh` debe terminar en `TODO CORRECTO`.
2. Seguir con `TASKS.md`. Lo primero es la lista de prueba física de `TEST_REPORT.md`.
3. `./exportar.sh` genera los entregables en `builds/`. Subir antes `version/code` y `version/name` en `game/export_presets.cfg` y `config/version` en `game/project.godot`.
