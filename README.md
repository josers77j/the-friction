# Taller de Neumáticos — Fase 1 (Bloque 1A + Pack 1 Blender + CameraRig)

Prototipo jugable en **Godot 4.7.2** (GDScript tipado, GdUnit4) y **Blender 5.3.1**. Hitos anteriores preservados en Git bajo los tags `prueba-0`, `fase-0` y `pack-1-blender`.

## Documentación SDD

- [docs/vision.md](docs/vision.md) — Visión de diseño, sistemas, sinergias e ideas candidatas.
- [docs/roadmap.md](docs/roadmap.md) — Hoja de ruta por fases (Fase 0 a Fase 6).
- [docs/specs/fase-0/](docs/specs/fase-0/00-overview.md) — Especificaciones de arquitectura base.
- [docs/specs/fase-1/01-block-1a.md](docs/specs/fase-1/01-block-1a.md) — Especificación del Bloque 1A.
- [docs/specs/art-metrics.md](docs/specs/art-metrics.md) — Contrato de medidas exactas de assets 3D (Blender → Godot).

## Cómo abrir y ejecutar

- **Desde el editor:** abre Godot (`open -a Godot`), abre `scenes/world/workshop.tscn` y pulsa **▶** (`Cmd + B` en macOS).
- **Desde terminal:**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --path /Users/josetrejo/develop/game
  ```

## Controles (estándar FPS en `project.godot`)

| Acción | Teclado y mouse | Mando |
|---|---|---|
| Moverse / impulsar taburete | `W A S D` | Stick izquierdo |
| Mirar | Mouse | Stick derecho |
| Saltar | `Espacio` | `A` |
| Agacharse (alternar) | `C` o `Ctrl` | `B` |
| Sentarse / levantarse del taburete | `E` | `X` |
| Usar herramienta / Bombear gato (mantener = liberar presión) / Patear / Lanzar rueda / Rayar pizarra | `Clic izquierdo` | `RT` |
| Tomar / Colocar / Devolver herramienta (mesa, repisa o mantener) / Recoger gato o birlos / Sujetar rueda | `Clic derecho` | `LT` |
| Devolver herramienta al estante (atajo rápido) | `G` | `LB` |
| Cinturón de herramientas (guardar / sacar herramientas pequeñas y birlos) | Mirar hacia abajo + `Clic derecho` | Mirar abajo + `LT` |
| Mostrar / ocultar ayuda | `F1` | `Y` |
| Liberar / capturar mouse | `Esc` | — |

## Recursos editables sin tocar código

- `data/tuning/player_movement.tres` — Velocidad, salto, agacharse, `camera_motion_intensity` (`0.0..1.0`), pivote de cuello, pisada en figura de 8 y rigidez/amortiguación de resortes de cámara.
- `data/tuning/stool_movement.tres` — Impulso, deslizamiento, rebote e inclinación del taburete.
- `data/balance/wheel_removal_balance.tres` — Resistencia por óxido, daño de patada/martillo, aceite, gato y agarre/rodado.
- `data/balance/repair_balance.tres` — Balance de reparaciones.
- `localization/strings.csv` — Textos localizados (`es` / `en`).

## Verificación automática (Headless + GdUnit4)

1. **Importación y chequeo de parseo:**
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game --import
   ```
2. **Suite de pruebas GdUnit4:**
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game \
     -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
     -a res://tests --ignoreHeadlessMode
   ```
3. **Smoke run de la escena principal:**
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game --quit-after 180
   ```
