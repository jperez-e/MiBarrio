# Arquitectura

La simulación no conoce la pantalla. La interfaz lee `Sim`, le pide acciones y escucha señales de `Bus`.

| Carpeta (`game/`) | Responsabilidad |
|---|---|
| `core/` | Autoloads: Bus, Content, Settings, Diag, Rules, Sim, Save, Flow |
| `time/ player/ economy/ inventory/ relationships/ employment/ education/ business/ quest/ events/ housing/ transportation/` | Un módulo de simulación por carpeta (`SimModule`) |
| `data/` | Todo el contenido en JSON |
| `world/` | Isometría, mapas, cielo, `game.gd` (orquesta) e `interactions.gd` (acción → sistema) |
| `npc/ dialogue/` | Rutinas, peatones, tráfico y conversaciones |
| `minigames/` | `Minigame` (base) y sus derivados |
| `ui/` | `UiKit` (estilo) y `Modal` (ventanas) |
| `audio/` | Canales Música, Efectos y Ambiente |
| `art/ tools/` | Pintores procedurales y generadores de arte y sonido |
| `tests/` | Pruebas; no se exportan |

**Contenido declarativo.** Condiciones y efectos son diccionarios (`{"money_min":900}`, `{"rel":{"chelo":8}}`) que interpreta `Rules`. Para añadir misiones, diálogos o eventos basta editar JSON.

**Guardado.** `{versión, suma SHA-256, datos}` escrito en temporal y renombrado, con copia `.bak`. Si el principal falla se usa el respaldo. `Save.migrate` actualiza versiones anteriores. Se guarda al cambiar de mapa, al dormir, cada 90 s y al pasar a segundo plano.

**Dibujo.** Rombos de 32×16. Edificios y objetos se cortan en columnas de 16 px ordenadas por su borde frontal, de modo que la profundidad es correcta sin casos especiales. El edificio que tapa al jugador se vuelve translúcido.

**Regenerar recursos.** `./generar_arte.sh` (necesita Node): `gen_art.gd` dibuja geometría con profundidad, los programas de `game/tools/arte/` añaden vehículos, plantas, suelos y personas, y `luz.js` ilumina todo. Sonidos: `gen_audio.gd`. Después, `--import`.

**Guía de misiones.** En `data/quests.json` cada objetivo lleva `how` y `at` o `loc`. `quest/guide.gd` lo convierte en un paso con destino o aplicación; `Guide.hop` da el tramo dentro del mapa actual; `world/trail.gd` dibuja el camino y `Game.guide_me` camina solo.
