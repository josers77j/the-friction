# Fase 0 — Simulación Pura, Datos `.tres`, InputMap y Localización

---

## 1. Simulación Pura (`scripts/sim/`)

Toda la lógica de dominio vive en `scripts/sim/` heredando únicamente de `RefCounted`.

### Reglas inviolables
1. **Cero dependencias de escena:** prohibido usar `Node`, `SceneTree`, `Input`, `DisplayServer` o rutas de nodos dentro de `scripts/sim/`.
2. **Separación estricta `evaluate()` vs. `apply()`:**
   - `RepairSim.evaluate(tire: TireState, method: int, balance: RepairBalance) -> RepairResult` es una **función pura**: calcula calidad, durabilidad, costo, tiempo, `works_now` y claves de notas, pero **NO modifica ningún campo de `tire`**.
   - `RepairSim.apply(tire: TireState, result: RepairResult) -> void` aplica la mutación al estado del neumático (`tire.repaired = true`, registro del método aplicado).
3. **Determinismo:** toda generación aleatoria recibe explícitamente un `RandomNumberGenerator` como parámetro.
4. **Notas como claves de traducción:** `RepairResult.note_keys: PackedStringArray` almacena claves semánticas (ej. `"NOTE_BLIND_REPAIR"`, `"NOTE_SIDEWALL_BAD_PRACTICE"`), nunca texto literario en español. La capa de UI traduce con `tr()`.

### Clases migradas en Fase 0
- `TireState` (`scripts/sim/tire_state.gd`)
- `RepairResult` (`scripts/sim/repair_result.gd`)
- `RepairSim` (`scripts/sim/repair_sim.gd`)
- `CustomerRequest` (`scripts/sim/customer_request.gd`) — retorna claves de traducción para `request_key(method)`.

---

## 2. Datos y Balance en Recursos `.tres` (`data/`)

Ningún número de balance o sensación puede quedar embebido en código de lógica.

### Recursos de Fase 0
1. **`PlayerMovementConfig`** (`scripts/data/player_movement_config.gd` → `data/tuning/player_movement.tres`):
   - `walk_speed`, `accel`, `friction`, `mouse_sens`, `stick_sens`, `carry_speed_mult`, `bob_amount`, `bob_freq`, `strafe_roll_deg`, `carry_roll_deg`, `stand_eye_height`.
2. **`RepairBalance`** (`scripts/data/repair_balance.gd` → `data/balance/repair_balance.tres`):
   - Tablas de calidad base por tipo de daño × método (`nail_tread_quality`, `cut_tread_quality`, `sidewall_cut_quality`).
   - `large_leak_threshold_mm` (`6.0`) y `large_leak_penalty` (`0.2`).
   - `blind_repair_multiplier` (`0.5`).
   - `min_working_quality` (`0.1`).
   - `min_durability_days` (`1`) y `max_durability_days` (`365`).
   - `method_time_sec: Array[int]` y `method_material_cost: Array[int]`.

---

## 3. InputMap Estándar y Formateo Dinámico de Controles

### Definición en `project.godot`
- Se elimina el registro imperativo de acciones en runtime (`InputSetup.ensure()`).
- Todas las acciones se definen en la sección `[input]` de `project.godot` con `deadzone = 0.2`, usando **`physical_keycode`** (para independencia de distribución de teclado español/inglés) + eventos de mando:
  - Movimiento: `move_forward`, `move_back`, `move_left`, `move_right`
  - Cámara mando: `look_left`, `look_right`, `look_up`, `look_down`
  - Acciones: `interact`, `hand_left`, `hand_right`, `repair_1`, `repair_2`, `repair_3`, `repair_4`, `toggle_help`

### Seguimiento de dispositivo y formateo
1. **`InputDeviceTracker` (`scripts/core/input_device_tracker.gd`, Autoload):**
   - `enum DeviceType { KEYBOARD_MOUSE, GAMEPAD }`
   - Escucha `_input(event)` y, si cambia el dispositivo activo, actualiza `current_device` y emite `device_changed(device: int)`.
2. **`InputPromptFormatter` (`scripts/core/input_prompt_formatter.gd`):**
   - `static func get_action_label(action: StringName, device: int) -> String`
   - Inspecciona `InputMap.action_get_events(action)` y retorna el nombre legible del primer evento correspondiente al dispositivo activo (p. ej. `"E"` o `"A"`, `"Clic izq."` o `"LT"`), traduciendo nombres de botones con `tr()`.
   - Garantiza que si el jugador reasigna teclas en el futuro, todos los prompts y el tablero del taller se actualizan automáticamente.

---

## 4. Localización (`tr()`)

- Archivo fuente: `localization/strings.csv` con columnas `keys,es,en` (codificación UTF-8).
- Godot importa automáticamente `.csv` a `.translation`, registrados en `project.godot` bajo `[internationalization]` → `locale/translations`.
- Idioma base de desarrollo: `es` (con columna `en` creada como estructura lista para traducción futura).
- Convención de claves:
  - `UI_*`: etiquetas de interfaz y ayuda (`UI_HELP_TITLE`, `UI_HELP_CONTROLS`, etc.).
  - `PROMPT_*`: prompts contextuales (`PROMPT_TEST_INTERACT`, etc.).
  - `REPAIR_METHOD_*`: nombres de métodos de reparación.
  - `NOTE_*`: notas de resultado de reparación (`NOTE_BLIND_REPAIR`, `NOTE_SIDEWALL_BAD_PRACTICE`).
  - `REQ_*`: peticiones base de clientes.
  - `INPUT_*`: nombres legibles de botones de mouse/mando (`INPUT_MOUSE_LEFT`, `INPUT_JOY_A`, etc.).

---

## 5. Criterios de Aceptación

- [ ] `RepairSim.evaluate()` no muta `tire.repaired` ni ningún otro campo de `TireState`; solo `RepairSim.apply()` modifica el estado.
- [ ] Modificar valores en `data/balance/repair_balance.tres` altera el resultado de `RepairSim.evaluate()` sin tocar código `.gd`.
- [ ] Todas las acciones de entrada existen en `project.godot` sin necesidad de ningún script de registro al arrancar.
- [ ] `InputPromptFormatter.get_action_label()` devuelve la etiqueta correcta para `KEYBOARD_MOUSE` y `GAMEPAD` leyendo directamente del `InputMap`.
- [ ] `localization/strings.csv` se importa sin errores en `--import` y `tr()` resuelve todas las claves de Fase 0 en español.
