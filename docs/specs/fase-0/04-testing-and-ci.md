# Fase 0 — Testing con GdUnit4, Verificación Headless y Cierre

---

## 1. Framework de Pruebas: GdUnit4

- **Versión:** GdUnit4 `v6.2.x` o `v7.x` compatible con **Godot 4.7.2**.
- **Ubicación:** `addons/gdUnit4/` (instalado desde el release oficial de GitHub / AssetLib y habilitado en `project.godot`).
- Se reemplaza el runner casero de la Prueba 0 (`tests/run_tests.gd`) por suites estándar que heredan de `GdUnitTestSuite`.

---

## 2. Suites de Pruebas Requeridas en Fase 0

### Pruebas unitarias (`tests/unit/`)
1. **`test_tire_state.gd`**
   - `angle_diff` con cruce de `355°`/`5°` → `10°`.
   - `is_spray_hit_leak` en banda vs. costado y tolerancia angular.
   - `TireState.random(rng)` determinista con semilla fija y rangos válidos por tipo de daño.
2. **`test_repair_sim.gd`**
   - **Pureza explícita:** llamar `RepairSim.evaluate(tire, method, balance)` **deja `tire.repaired == false`** y no altera ningún campo del neumático.
   - Llamar `RepairSim.apply(tire, result)` marca `tire.repaired == true`.
   - Casos de negocio: `NEW_TIRE` (calidad `1.0`, `365` días), `SIDEWALL_CUT + PATCH` (`works_now == true`, calidad `< 0.3`, clave `NOTE_SIDEWALL_BAD_PRACTICE`), fuga no localizada (clave `NOTE_BLIND_REPAIR` y calidad a la mitad), ordenamiento `PATCH_PLUG > PATCH > PLUG`.
   - Sensibilidad a datos: pasar un `RepairBalance` modificado cambia los resultados sin cambiar código.
3. **`test_player_fsm.gd`**
   - Transición inicial entra al estado inicial configurado.
   - Transición `A → B` ejecuta `A.exit()` antes de `B.enter(payload)` y emite `state_changed`.
   - Transición a un estado inexistente no crashea y mantiene el estado actual.
4. **`test_input_formatter.gd`**
   - `InputPromptFormatter.get_action_label(&"interact", KEYBOARD_MOUSE)` y `GAMEPAD` reflejan los eventos configurados en `InputMap`.
5. **`test_vfx_pool.gd`**
   - Solicitar emisores reutiliza instancias existentes sin superar la capacidad máxima del pool.

### Pruebas de integración (`tests/integration/`)
6. **`test_interaction_detector.gd`**
   - Raycast con línea de visión limpia detecta `test_interactable.tscn` dentro de `max_distance` y dispara `interacted`.
   - Fuera de `max_distance` o con `enabled = false` no detecta ni dispara.
   - **Oclusión por pared:** colocar un `StaticBody3D` en capa `world` entre el raycast y el `Interactable` bloquea la detección.
7. **`test_smoke_fase0.gd`**
   - Instancia `scenes/world/sandbox_fase0.tscn` sin errores, verifica que existen `Player`, `Hud` y al menos un `Interactable`.

---

## 3. Comandos Estándar de Verificación (macOS / Headless)

Todos los cambios de Fase 0 en adelante deben pasar los 3 pasos siguientes:

### Paso 1 — Importación limpia y verificación de parseo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game --import
```
- **Criterio:** código de salida `0` y cero líneas con `SCRIPT ERROR` o `Parse Error`.

### Paso 2 — Ejecución de GdUnit4 en modo headless
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game \
  -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
  -a res://tests --ignoreHeadlessMode
```
- **Salvaguarda crítica contra falsos positivos:** Godot y los runners CLI pueden salir con código `0` incluso si no descubrieron ningún test (por ruta mal escrita o error de carga). La verificación **no es válida** a menos que la salida confirme explícitamente:
  - Número de tests ejecutados **> 0** (todos los archivos en `tests/unit/` y `tests/integration/`).
  - `0` fallos y `0` errores.

### Paso 3 — Smoke run de la escena principal
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/josetrejo/develop/game --quit-after 180
```
- **Criterio:** código de salida `0` y cero `SCRIPT ERROR` (avisos del sistema sobre captura de mouse en modo headless son aceptables).

---

## 4. Checklist de Cierre de Fase 0 *(Definition of Done)*

- [ ] Estructura definitiva de carpetas creada según `00-overview.md`.
- [ ] Capas de colisión 1–8 nombradas en `project.godot` y aplicadas en escenas `.tscn`.
- [ ] InputMap completo en `project.godot` + `InputDeviceTracker` + `InputPromptFormatter`.
- [ ] `localization/strings.csv` importado y textos de Fase 0 resueltos vía `tr()`.
- [ ] FSM del jugador (`PlayerStateMachine` + `WalkingState`) y `Interactable` + `InteractionDetector` desacoplados con `UiEvents`.
- [ ] Simulación pura (`evaluate()` sin mutar + `apply()`) usando `data/balance/repair_balance.tres`.
- [ ] `VfxPool` y materiales compartidos en `data/materials/*.tres`.
- [ ] GdUnit4 instalado y corriendo en verde (Paso 1, Paso 2 con conteo > 0, y Paso 3).
- [ ] Prueba manual rápida en `sandbox_fase0.tscn`: caminar y mirar con teclado/mouse y mando, apuntar al objeto de prueba, ver prompt traducido con la tecla/botón correcto, interactuar y ver el mensaje en HUD.
