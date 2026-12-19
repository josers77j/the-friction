# Taller de Neumáticos — Fase 0 (Arquitectura Base)

Base arquitectónica limpia en **Godot 4.7.2** (GDScript con tipado estático) preparada para el desarrollo guiado por especificaciones (SDD). El prototipo inicial quedó preservado en Git bajo el tag `prueba-0`.

## Documentación SDD

- [docs/vision.md](docs/vision.md) — Visión de diseño, sistemas, sinergias e ideas candidatas.
- [docs/roadmap.md](docs/roadmap.md) — Hoja de ruta por fases (Fase 0 a Fase 6).
- [docs/specs/fase-0/](docs/specs/fase-0/00-overview.md) — Especificaciones de arquitectura, capas de colisión, FSM, interacción, simulación pura y testing.

## Cómo abrir y ejecutar

- **Desde el editor:** abre Godot (`open -a Godot`), carga `project.godot` y pulsa **F5** (ejecuta `scenes/world/sandbox_fase0.tscn`).
- **Desde terminal:**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --path /Users/josetrejo/develop/game
  ```

## Controles (definidos en `project.godot`)

| Acción | Teclado y mouse | Mando |
|---|---|---|
| Moverse | `W A S D` | Stick izquierdo |
| Mirar | Mouse | Stick derecho |
| Interactuar | `E` | `A` |
| Mostrar / ocultar ayuda | `F1` | `Y` |
| Liberar / capturar mouse | `Esc` | — |

## Recursos editables sin tocar código

- `data/tuning/player_movement.tres` — Velocidad, aceleración, fricción, sensibilidad, *head bob* y *strafe roll*.
- `data/balance/repair_balance.tres` — Tablas de calidad, penalizaciones, durabilidad, costos y tiempos de reparación.
- `data/materials/*.tres` — Materiales compartidos de la escena.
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
