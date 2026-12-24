# Informe de pruebas · 0.2.0 · 24-12-2026

## Automáticas (ejecutadas en Windows con `./probar.sh`)
| Prueba | Resultado |
|---|---|
| Compilación de scripts | 88 de 88 |
| Suite de sistemas | 1862 comprobaciones, 0 fallos |
| Partida con entrada simulada (toque, arrastre, dos dedos, teclado, Atrás) | 35 comprobaciones, 0 fallos |

La suite cubre integridad de datos, accesibilidad de cada puerta y punto en los 22 mapas, colisiones (2.500 pasos al azar), tiempo, inventario, compraventa, economía, empleo y ascenso, las 7 carreras completas, los 9 negocios, relaciones, viviendas, transporte, guardado, corrupción, recuperación, migración y desmayo.

La prueba `guia` comprueba que cada objetivo de las 28 misiones explica cómo cumplirse y apunta a un sitio alcanzable a las 8, 13 y 17 h. La partida simulada usa «Llévame» dentro de casa y desde casa hasta el mostrador del colmado; el tramo con transporte a El Centro no se ha automatizado.

**Lo que no prueba:** en misiones se verifica que el sistema las completa al cumplirse sus objetivos, y aparte que cada objetivo tiene un origen en el juego; no se jugaron las 28 de principio a fin.

**Vidas simuladas (42 días).** Siete perfiles normales terminan con RD$22,000 a 36,000 de patrimonio. Uno que lo descuida todo acaba con RD$3,750 de deuda y puede seguir jugando.

## Visuales
Capturas de todos los mapas, ventanas y minijuegos a 1280×720, y muestras a 20:9 y 4:3 con texto al 125 %, revisadas a mano.

## Rendimiento medido en PC (i5-4570S, Intel HD 4600, 1280×720, sin límite)
| Escena | FPS medio | p99 |
|---|---|---|
| Barrio, día | 61 | 31.9 ms |
| Barrio, noche | 56 | 23.3 ms |
| Centro, día | 73 | 19.7 ms |
| Centro, noche | 62 | 21.9 ms |
| Interior | 100 | 13.1 ms |

Memoria estática 131 MB y texturas 176 MB como máximo. El equipo tenía otras cargas durante la medición. **No hay ninguna medición en Android.**

## APK (`builds/MiBarrio.apk`)
Firma v2 y v3 válida · solo `arm64-v8a` · objetivo Android 16 (API 36) · único permiso: vibración · `zipalign -P 16` correcto · segmentos ELF alineados a 16 KB · sin pruebas ni herramientas dentro.

## Pruebas físicas
La persona usuaria confirmó que la 0.1.0 funciona en su Android. Pendiente con la 0.2.0:
- [ ] Se instala encima de la 0.1.0 y conserva la partida
- [ ] Menú, creación y primera caminata con joystick
- [ ] Caminar y tocar un botón con la otra mano
- [ ] El marco de la cámara no tapa controles
- [ ] Gesto Atrás cierra ventanas y abre la pausa
- [ ] Cambiar de aplicación, volver y comprobar la partida
- [ ] Cerrar desde recientes y usar «Continuar»
- [ ] Sonido, volúmenes y vibración
- [ ] 20 minutos de juego: temperatura, batería y FPS (Configuración → Diagnóstico → Exportar)
