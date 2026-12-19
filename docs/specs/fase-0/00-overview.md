# Fase 0 — Visión General, Convenciones y Transición

> Especificación marco de la Fase 0. Define el alcance, la estructura definitiva del proyecto, las convenciones de código y los criterios de cierre antes de escribir código de producción.

---

## 1. Propósito

Establecer una arquitectura limpia, modular y testeable en **Godot 4.7+ (GDScript tipado)** que corrija de raíz las 10 malas prácticas identificadas en la Prueba 0:

1. Construcción de geometría y colisiones por código en lugar de escenas `.tscn`.
2. Controlador de jugador monolítico (`player.gd` haciendo demasiado).
3. Interacciones por chequeo de tipo (`if collider is Stool`).
4. Referencias directas entre jugador, estaciones y HUD.
5. Función `evaluate()` mutando el estado del neumático.
6. Tablas de balance y números mágicos embebidos en código.
7. Falta de capas de colisión con nombre y desactivación total de colisiones al cargar objetos.
8. Teleports/tweens que ignoran colisiones físicas.
9. Instanciación repetida de partículas y materiales en runtime.
10. Textos literales en código, prompts duplicados y registro imperativo de controles en runtime.

---

## 2. Alcance

### Dentro de alcance (Fase 0)
- Estructura definitiva de carpetas y convenciones GDScript.
- Configuración de `project.godot`: capas de colisión 1–8 nombradas, InputMap estándar y localización.
- Escenas `.tscn` base (`world`, `player`, `ui` y un objeto `Interactable` de prueba).
- Máquina de estados finita (FSM) del jugador con `WalkingState` y contrato listo para estados de Fase 1.
- Sistema de interacción desacoplado (`Interactable` + `InteractionDetector`) y bus tipado `UiEvents`.
- Simulación pura migrada (`TireState`, `RepairResult`, `RepairSim` con `evaluate()`/`apply()` separados, `CustomerRequest`) alimentada por recursos `.tres`.
- Formateador dinámico de controles (`InputDeviceTracker` + `InputPromptFormatter`) y localización base (`localization/strings.csv` + `tr()`).
- Integración de **GdUnit4** y pruebas unitarias + de integración en modo headless.
- Escena vertical mínima de verificación (`scenes/world/sandbox_fase0.tscn`): suelo, paredes, jugador caminando, un objeto `Interactable` de prueba y HUD conectado exclusivamente por señales.

### Fuera de alcance (queda para Fase 1+)
- Banco de trabajo completo, spray de burbujas, taburete completo y lanzamiento de neumáticos.
- Vehículos, gato hidráulico, birlos, rueda pegada, TPMS y diagnóstico visual.
- NPCs, diálogos, economía, tablero físico y assets finales.

---

## 3. Estructura objetivo de carpetas

```text
/
├── addons/
│   └── gdUnit4/                  # Framework de pruebas (compatible Godot 4.7)
├── data/
│   ├── balance/                  # Recursos .tres de balance (p. ej. repair_balance.tres)
│   ├── materials/                # StandardMaterial3D compartidos (.tres)
│   └── tuning/                   # Recursos .tres de game feel (p. ej. player_movement.tres)
├── docs/
│   ├── vision.md
│   ├── roadmap.md
│   └── specs/
│       └── fase-0/               # Especificaciones de esta fase
├── localization/
│   └── strings.csv               # Tabla de traducciones (keys, es, en)
├── scenes/
│   ├── player/                   # player.tscn
│   ├── props/                    # test_interactable.tscn (y futuras entidades)
│   ├── ui/                       # hud.tscn
│   └── world/                    # sandbox_fase0.tscn
├── scripts/
│   ├── core/                     # UiEvents, InputDeviceTracker, InputPromptFormatter, VfxPool
│   ├── data/                     # Clases Resource (@export) para data/
│   ├── interaction/              # Interactable, InteractionDetector
│   ├── player/                   # Player (rig delgado), PlayerStateMachine, PlayerState
│   │   └── states/               # walking_state.gd (y futuros stool_state.gd, docked_state.gd)
│   ├── sim/                      # Lógica pura sin nodos (TireState, RepairSim, etc.)
│   └── ui/                       # hud.gd
└── tests/
    ├── unit/                     # Pruebas de simulación pura, FSM y formateador
    └── integration/              # Pruebas de escenas, raycast con capas y smoke test
```

---

## 4. Convenciones obligatorias de GDScript

- **Tipado estático obligatorio** en variables, parámetros y tipos de retorno (evitar `Variant` implícito).
- **Nomenclatura:**
  - `PascalCase` para `class_name` y nombres de nodos en `.tscn`.
  - `snake_case` para archivos `.gd`/`.tscn`/`.tres`, variables, funciones y señales.
  - `SCREAMING_SNAKE_CASE` para constantes y valores de `enum`.
- **Cero números mágicos de balance** en `.gd`: todo valor de jugabilidad, economía o física ajustable vive en un `Resource` (`.tres`).
- **Cero texto visible literal** en `.gd`: todo texto al jugador usa `tr("CLAVE_SEMANTICA")`.
- **Escenas sobre código:** mallas, `CollisionShape3D`, marcadores y jerarquías de entidades se definen en `.tscn`, no construyendo nodos en `_ready()`.

---

## 5. Decisión pendiente antes de implementar código

La Prueba 0 actual ocupa `scenes/`, `scripts/`, `config/` y `tests/`. Antes de escribir código de Fase 0, el usuario debe elegir una de estas dos opciones (**no se moverá ni borrará nada sin confirmación explícita**):

- **Opción A *(Recomendada)*:** el usuario hace un commit y tag `prueba-0` en Git para conservar el prototipo en el historial, y luego limpiamos las carpetas de trabajo para construir la Fase 0 directamente en las rutas definitivas.
- **Opción B:** mover los archivos actuales de la Prueba 0 a `archive/prueba-0/` como referencia local y construir la Fase 0 limpia en la raíz del proyecto.

---

## 6. Índice de especificaciones de Fase 0 y Definition of Done

Esta fase se considera **cerrada** cuando todos los criterios de aceptación de las siguientes especificaciones estén implementados y verificados:

1. [01-architecture-and-physics.md](01-architecture-and-physics.md) — Escenas `.tscn`, capas de colisión 1–8, física segura y pooling/materiales compartidos.
2. [02-player-fsm-and-interaction.md](02-player-fsm-and-interaction.md) — Máquina de estados del jugador, componente `Interactable` y bus `UiEvents`.
3. [03-simulation-data-and-l10n.md](03-simulation-data-and-l10n.md) — Simulación pura (`evaluate`/`apply`), recursos `.tres`, InputMap estándar y localización `tr()`.
4. [04-testing-and-ci.md](04-testing-and-ci.md) — Integración de GdUnit4, comandos headless con salvaguarda contra falsos positivos y checklist de cierre.
