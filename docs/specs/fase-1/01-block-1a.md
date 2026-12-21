# Fase 1 — Bloque 1A: El Taller, Arranque Continuo y Sacar la Rueda

> Especificación SDD del Bloque 1A. Construye la primera mitad jugable de la Fase 1 sobre la arquitectura limpia de Fase 0.

---

## 1. Alcance del Bloque 1A

- **Escena del taller (`scenes/world/workshop.tscn`):** suelo 14×10, calle asfaltada afuera, abertura de garaje, estante con herramientas, silla inicial, taburete, sedán en bahía y neumáticos de práctica.
- **Inicio continuo tipo *God of War* (`SeatedIntroState`):** el menú inicial es el jugador sentado viendo el taller y el sedán del primer encargo; al pulsar *Comenzar* se levanta suavemente sin corte de cámara hacia `WalkingState`.
- **Movilidad completa sobre FSM:** `SeatedIntroState`, `WalkingState` y `StoolState` (taburete con ruedas, inercia, rebote y sacudida), más `Hands` con agarre físico seguro de neumáticos (colisión activa contra `world`, excluyendo `player`) y lanzamiento rodando.
- **Ciclo físico de desmontaje de rueda (sin bloqueos):**
  - **Gato hidráulico (`JackSim`):** colocación en punto de apoyo, bloqueo/apertura de válvula (`E`/`A`) y bombeo (`Clic der.`/`RT`). Bombear con válvula abierta no levanta y avisa al jugador.
  - **Llave de cruz + birlos físicos perdibles:** quitar los 5 birlos del buje (incluso si el coche aún no está levantado); cada birlo cae físicamente al suelo y puede recogerse.
  - **Rueda pegada al buje (`WheelHubSim`):** si viene oxidada, el jugador puede despegarla combinando **patadas** (manos vacías), **martillo/mazo** y/o **aceite penetrante**. Al soltarse cae como `TireBody` rodable.

---

## 2. Reglas de Simulación Pura

- `JackSim.evaluate_pump(jack, balance)` y `WheelHubSim.evaluate(hub, action, is_car_raised, balance)` son **estrictamente puras** (no mutan el estado). Las mutaciones ocurren solo en `apply_pump` / `apply`.
- Todos los parámetros numéricos viven en `data/balance/wheel_removal_balance.tres` y `data/tuning/stool_movement.tres`.
- Quitar los 5 birlos sin levantar el coche está permitido, pero el peso del coche retiene la rueda hasta levantarla con el gato.

---

## 3. Criterios de Aceptación

- [ ] Las 7 suites de Fase 0 siguen pasando sin modificaciones destructivas.
- [ ] `test_wheel_hub_sim.gd`, `test_jack_sim.gd` y `test_smoke_workshop_1a.gd` pasan en GdUnit4 CLI con `0` errores, `0` fallos y `0` orphans.
- [ ] Cero `StandardMaterial3D.new()` en `scripts/` y cero acoplamiento directo al `Hud` en `scripts/player/` y `scripts/interaction/`.
- [ ] `--import` y `--quit-after 180` terminan con código `0` y sin `SCRIPT ERROR`.
