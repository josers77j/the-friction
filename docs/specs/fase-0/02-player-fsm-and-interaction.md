# Fase 0 — Máquina de Estados del Jugador, `Interactable` y Señales

---

## 1. Máquina de Estados del Jugador (FSM)

Para evitar que `player.gd` crezca de forma incontrolable con cada mecánica (taburete, bancos, vehículos, camilla), el jugador se divide en un **rig delgado** y una **máquina de estados basada en nodos**.

### Componentes

1. **`Player` (`scripts/player/player.gd`, `CharacterBody3D`):**
   - Expone únicamente referencias del rig (`head`, `camera`, `interaction_detector`, `state_machine`) y configuración (`movement_config: PlayerMovementConfig`).
   - Maneja el foco de ventana (`NOTIFICATION_APPLICATION_FOCUS_OUT` → libera mouse) y `ui_cancel` (`Esc` → alterna captura de mouse cuando no es headless).
   - Delega entrada y actualización a `PlayerStateMachine`. No contiene lógica de taburete, banco ni detección por tipo de objeto.

2. **`PlayerState` (`scripts/player/player_state.gd`, `Node`):**
   - Clase base abstracta para todos los estados del jugador:
     ```gdscript
     class_name PlayerState
     extends Node

     signal transition_requested(next_state_name: StringName, payload: Dictionary)

     var player: Player

     func enter(_payload: Dictionary = {}) -> void: pass
     func exit() -> void: pass
     func handle_input(_event: InputEvent) -> void: pass
     func physics_update(_delta: float) -> void: pass
     func update(_delta: float) -> void: pass
     ```

3. **`PlayerStateMachine` (`scripts/player/player_state_machine.gd`, `Node`):**
   - Registra automáticamente a sus hijos de tipo `PlayerState` por nombre (`StringName`).
   - Recibe `initial_state: NodePath` exportado.
   - Gestiona transiciones seguras: llama `current.exit()` → cambia `current` → llama `next.enter(payload)` → emite señal `state_changed(previous_name: StringName, current_name: StringName)`.
   - Ignora transiciones a un estado inexistente reportando `push_error` sin crashear.

4. **Estados en Fase 0:**
   - **`WalkingState` (`scripts/player/states/walking_state.gd`):** implementa caminar (`move_*`), mirar con mouse y stick derecho (`look_*`), gravedad, *head bob* y *strafe roll* leyendo exclusivamente desde `PlayerMovementConfig` (`.tres`).
   - **Contrato para Fase 1:** agregar `StoolState` y `DockedState` solo requerirá añadir nuevos nodos hijos `PlayerState` a `PlayerStateMachine` en `player.tscn`, sin modificar `Player` ni `WalkingState`.

---

## 2. Sistema de Interacción Desacoplado (`Interactable`)

### Regla de oro
**Está estrictamente prohibido** escribir chequeos de tipo concreto (`if collider is Stool`, `if collider is Workbench`) dentro del jugador o del detector.

### Componentes

1. **`Interactable` (`scripts/interaction/interactable.gd`, `Node` o `Area3D`):**
   - Propiedades `@export`:
     - `interaction_id: StringName`
     - `prompt_key: String` (clave de traducción para `tr()`)
     - `action_name: StringName = &"interact"` (acción del `InputMap` que lo dispara)
     - `max_distance: float = 2.5`
     - `enabled: bool = true`
   - Contrato:
     - `can_interact(actor: Node) -> bool`: por defecto retorna `enabled` (puede sobreescribirse en subclases).
     - `get_prompt_key(actor: Node) -> String`: por defecto retorna `prompt_key` (permite prompts dinámicos por estado del objeto).
     - `interact(actor: Node) -> void`: si `can_interact(actor)` es `true`, emite `interacted.emit(actor)`.
   - Señal: `signal interacted(actor: Node)`.

2. **`InteractionDetector` (`scripts/interaction/interaction_detector.gd`, `RayCast3D`):**
   - Hijo de `Camera3D`, con `collision_mask = world | interactables` y `collide_with_areas = true`.
   - En cada tick físico:
     1. Actualiza el raycast (`force_raycast_update()`).
     2. Si colisiona, busca un `Interactable` en el collider o entre sus hijos directos (sin conocer el tipo del objeto padre).
     3. Verifica `distancia <= interactable.max_distance` y `interactable.can_interact(player)`.
     4. Si cambia el foco o el prompt, emite `focus_changed(interactable)` y notifica a `UiEvents.emit_prompt_changed(...)`.
   - Al pulsar la acción del interactuable enfocado (`interact`), invoca `focused.interact(player)`.

---

## 3. Comunicación por Señales (`UiEvents`)

- **Relación padre ↔ hijo:** señales directas conectadas en código/escena (ej. `PlayerState` → `PlayerStateMachine`).
- **Eventos transversales hacia la interfaz:** Autoload tipado y minimalista `UiEvents` (`scripts/core/ui_events.gd`) registrado en `project.godot`:
  - `signal prompt_changed(prompt_key: String, action_name: StringName)`
  - `signal message_requested(message_key: String, duration_sec: float)`
  - `signal help_toggled()`
- **`Hud` (`scripts/ui/hud.gd`):** se suscribe en `_ready()` a `UiEvents` y a `InputDeviceTracker.device_changed`. Ni `Player`, ni `InteractionDetector`, ni ningún `Interactable` conocen la existencia del `Hud`.

---

## 4. Criterios de Aceptación

- [ ] `PlayerStateMachine` ejecuta `enter`/`exit` en orden exacto y emite `state_changed`; transiciones a estados inexistentes no lanzan excepción fatal.
- [ ] `WalkingState` funciona con teclado/mouse y mando leyendo únicamente de `data/tuning/player_movement.tres`.
- [ ] `InteractionDetector` detecta `test_interactable.tscn` sin referencias a su clase concreta y respeta `max_distance`, `enabled` y oclusión por paredes en capa `world`.
- [ ] Al interactuar con `test_interactable.tscn`, se emite `interacted`, se dispara `UiEvents.message_requested` y el `Hud` muestra el mensaje traducido sin acoplamiento directo.
- [ ] `grep` en `scripts/player/` y `scripts/interaction/` confirma 0 referencias directas a `Hud` o a clases concretas de props/estaciones.
