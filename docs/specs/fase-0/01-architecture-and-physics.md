# Fase 0 — Arquitectura de Escenas, Capas de Colisión, Física Segura y Rendimiento

---

## 1. Principio de Escena por Entidad (`.tscn`)

Cada entidad del juego es una escena autocontenida en `scenes/`:
- **En `.tscn`:** jerarquía de nodos, `MeshInstance3D`, `CollisionShape3D`, `Marker3D`, referencias a materiales compartidos (`data/materials/*.tres`) y configuración de capas de colisión.
- **En `.gd`:** exclusivamente lógica, estado y señales. Un script no debe construir su propia geometría ni sus colisiones en `_ready()`.

**Escenas mínimas requeridas en Fase 0:**
- `scenes/player/player.tscn`: `CharacterBody3D`, `CollisionShape3D`, `Head` → `Camera3D` → `InteractionDetector` (`RayCast3D`), y `PlayerStateMachine` con hijo `WalkingState`.
- `scenes/props/test_interactable.tscn`: cuerpo estático/área de prueba con componente `Interactable` para verificar detección, bloqueo por paredes y emisión de señales al HUD.
- `scenes/ui/hud.tscn`: `CanvasLayer` con mira central, etiqueta de prompt, etiqueta de mensaje temporal y panel de ayuda.
- `scenes/world/sandbox_fase0.tscn`: escena principal de verificación con suelo, paredes, iluminación básica, `Player`, al menos un `test_interactable.tscn` (y una pared intermedia para probar oclusión) y `Hud`.

---

## 2. Capas de Colisión (Capas 1–8)

Todas las capas deben declararse con nombre en `project.godot` bajo `[layer_names]` → `3d_physics`:

| Capa | Bit | Nombre | Uso |
|---:|---:|---|---|
| 1 | `1` | `world` | Suelo, paredes, techo, muebles/estructuras estáticas |
| 2 | `2` | `player` | Cuerpo `CharacterBody3D` del jugador |
| 3 | `4` | `tires` | Neumáticos físicos y ruedas desmontadas |
| 4 | `8` | `interactables` | Áreas/cuerpos detectables por el raycast de interacción |
| 5 | `16` | `vehicles` | Chasis y ruedas montadas *(reservado Fase 1)* |
| 6 | `32` | `props` | Taburete, herramientas sueltas, birlos, cajas |
| 7 | `64` | `npcs` | Clientes y personal *(reservado Fase 2+)* |
| 8 | `128` | `triggers` | Zonas de bahía, slots, sensores sin bloqueo físico |

### Matriz obligatoria de `collision_layer` y `collision_mask`

| Entidad | `collision_layer` | `collision_mask` | Motivo |
|---|---|---|---|
| **Mundo estático** | `world` | — | Base fija contra la que colisiona todo |
| **Jugador** | `player` | `world \| tires \| vehicles \| props \| npcs` | No colisiona con triggers ni consigo mismo |
| **Raycast de interacción** | — | `world \| interactables` | Detecta interactuables y **las paredes bloquean la línea de visión** |
| **Neumático libre** | `tires \| interactables` | `world \| player \| tires \| vehicles \| props` | Rueda físicamente y es interactuable |
| **Neumático sujeto** | `tires` | `world \| vehicles \| props` | **Mantiene colisión con `world`**, excluye `player` para no empujarlo |
| **Prop / Taburete libre** | `props \| interactables` | `world \| player \| tires \| vehicles \| props` | Se puede empujar e interactuar |
| **Interactuable estático** | `world \| interactables` *(o `Area3D` hijo en `interactables`)* | — | Bloquea paso físico y responde al raycast |

---

## 3. Reglas de Física Segura

Las siguientes reglas eliminan los defectos detectados en la Prueba 0 y aplican a Fase 0 y todas las fases posteriores:

1. **Prohibido desactivar toda colisión al sujetar objetos:**
   - Ningún objeto cargado puede ponerse en `collision_layer = 0` + `collision_mask = 0` y teletransportarse vía `global_transform` dentro de una pared.
   - Al sujetar un `RigidBody3D`, el objeto mantiene colisión contra `world` (capa 1) y excluye `player` (capa 2), moviéndose hacia el punto de agarre mediante velocidad controlada o movimiento con detección de colisión (`ShapeCast3D` / `move_and_collide`).
2. **Prohibido acoplar (`dock`) al jugador ignorando colisiones:**
   - Antes de acoplar al jugador a cualquier estación o marcador, se debe validar que el espacio de destino esté libre (`test_move` o `ShapeCast3D` con la cápsula del jugador) o desplazar usando `move_and_slide()`.
   - Si el punto de destino está obstruido, el acople falla suavemente y solicita un aviso al HUD en lugar de incrustar al jugador en geometría.

---

## 4. Rendimiento Base: Materiales Compartidos y Pooling

1. **Materiales compartidos:**
   - Los materiales base de prototipado y entorno viven en `data/materials/*.tres` (ej. `mat_floor.tres`, `mat_wall.tres`, `mat_prop_accent.tres`).
   - Está prohibido ejecutar `StandardMaterial3D.new()` en bucles, por cada partícula o por cada instancia de un mismo tipo de objeto.
2. **Reutilización de emisores de partículas (`VfxPool`):**
   - Proveer un utilitario ligero `scripts/core/vfx_pool.gd` (o emisores `CPUParticles3D` persistentes en escena) que reutilice instancias preasignadas llamando a `restart()` en lugar de crear y hacer `queue_free()` en ráfagas frecuentes (como el rociado cada `0.08 s`).

---

## 5. Criterios de Aceptación

- [ ] `project.godot` declara los 8 nombres de capas en `[layer_names]` → `3d_physics`.
- [ ] `player.tscn`, `test_interactable.tscn`, `hud.tscn` y `sandbox_fase0.tscn` existen como archivos `.tscn` válidos y sin construcción de mallas/colisiones por código en `_ready()`.
- [ ] Un raycast de interacción en integración **detecta** un `Interactable` en línea directa y **queda bloqueado** si hay una pared en capa `world` entre la cámara y el objeto.
- [ ] Ningún script de Fase 0 instancia `StandardMaterial3D.new()` en runtime.
- [ ] `VfxPool` cuenta con prueba unitaria verificando reutilización de instancias sin exceder el tamaño del pool.
