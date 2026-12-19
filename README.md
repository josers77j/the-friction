# Taller - Prueba 0

Prototipo mínimo en primera persona (Godot 4.7.2, GDScript tipado) para probar las sensaciones base del taller: caminar, taburete con ruedas e inercia, dos manos independientes, rodar neumáticos y un banco mínimo para encontrar fugas y reparar sin bloquear al jugador.

## Cómo abrir y ejecutar

- **Desde el editor:** abre Godot (`open -a Godot`), importa `/Users/josetrejo/develop/game/project.godot` y pulsa **F5**.
- **Desde terminal:**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --path /Users/josetrejo/develop/game
  ```

## Controles

| Acción | Teclado y mouse | Mando |
|---|---|---|
| Moverse / impulsar taburete / girar neumático en banco | `W A S D` | Stick izquierdo |
| Mirar | Mouse | Stick derecho |
| Sujetar neumático (mantener) | `Clic izquierdo` | `LT` |
| Lanzar neumático rodando / Rociar agua jabonosa en banco | `Clic derecho` | `RT` |
| Sentarse en taburete / Montar neumático en banco / Salir | `E` | `A` |
| Reparar en banco (Tapón / Parche / Hongo / Nuevo) | `1` `2` `3` `4` | Cruceta (`Izq` / `Arr` / `Der` / `Aba`) |
| Crear nuevo neumático en la entrada | `R` | `Back` / `Select` |
| Mostrar / ocultar ayuda | `F1` | `Y` |
| Liberar / capturar mouse | `Esc` | — |

## Ajuste de sensaciones (tuning)

Sin tocar código, puedes editar los valores de movimiento y taburete en:
- `config/player_tuning.tres` (velocidad, aceleración, fricción, sensibilidad, balanceo y peso al cargar)
- `config/stool_tuning.tres` (impulso, deslizamiento, velocidad máxima, rebote, altura al sentarse e inclinación)

## Cómo ejecutar las pruebas automáticas

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game --script res://tests/run_tests.gd
```
