# Hoja de Ruta por Fases — Taller de Neumáticos

> Plan de construcción incremental basado en [vision.md](vision.md). Cada fase debe ser jugable, verificable y divertida por sí sola antes de sumar la siguiente capa.

---

## Forma de trabajo SDD por fase

1. **Spec:** redactar las especificaciones de la fase en `docs/specs/<fase>/` con reglas claras, entradas/salidas y criterios de aceptación.
2. **Revisión:** validar la spec y resolver ambigüedades antes de tocar código.
3. **Implementación:** construir simulación pura primero y luego la presentación en Godot.
4. **Verificación:** correr pruebas automáticas headless (GdUnit4) para lógica + lista de prueba manual para sensaciones (*game feel*).
5. **Cierre:** verificar que todos los criterios de salida (*Definition of Done*) se cumplan antes de abrir la siguiente fase.

---

## Fase 0 — Arquitectura Base y Estándares

**Objetivo:** establecer una base limpia en Godot que corrija explícitamente las malas prácticas detectadas en la Prueba 0 y prepare el proyecto para escalar sin romperse.

**Alcance:**
- **Escenas `.tscn` por entidad** (`player.tscn`, `tire.tscn`, `stool.tscn`, `workbench.tscn`, etc.) en lugar de construir geometría y colisiones por código.
- **Máquina de estados del jugador** (un script por estado: caminar, taburete, acoplado a estación) evitando un controlador monolítico.
- **Componente `Interactable` genérico:** cada objeto declara su acción y texto de ayuda; el jugador no pregunta por tipos concretos.
- **Desacoplamiento por señales / bus de eventos:** el HUD y los sistemas reaccionan a señales en lugar de referencias directas.
- **Simulación estrictamente pura:** separar `evaluate()` (sin efectos secundarios) de `apply()` (cambio de estado).
- **Datos y balance en recursos `.tres`:** calidades, costos, tiempos, radios, física y tablas fuera del código.
- **Capas de colisión nombradas:** `world`, `player`, `tires`, `interactables`, `vehicles` con máscaras explícitas.
- **Movimiento físico seguro:** respetar colisiones al sujetar objetos o acoplarse (sin teleports ni tweens que atraviesen paredes).
- **Rendimiento base:** reutilización de emisores de partículas (*pooling*) y materiales compartidos.
- **Localización e InputMap estándar:** textos vía `tr()` y acciones definidas en `project.godot` (preparado para reasignación de teclas/mando).
- **Suite de pruebas:** integrar **GdUnit4** ejecutable en modo headless.

**Dependencias:** aprobación de `docs/vision.md` y `docs/roadmap.md`.

**Criterios de salida (Definition of Done):**
- Estructura de carpetas, convenciones y specs base documentadas en `docs/specs/fase-0/`.
- Escena mínima funcional migrada a la nueva arquitectura (caminar + un objeto `Interactable` + HUD por señales).
- Suite GdUnit4 corriendo en verde en modo headless y cero errores de parseo en `--import`.

---

## Fase 1 — El Oficio Puro *(Vertical Slice)*

**Objetivo:** lograr que el núcleo físico de recibir un coche, diagnosticar y reparar/cambiar un neumático sea táctil, claro y divertido por sí solo con un único tipo de vehículo.

**Alcance:**
- **Movilidad afinada:** caminar con peso, taburete con ruedas e inercia, rodar neumáticos, cargar y posicionar en vehículo/máquinas.
- **Inicio continuo tipo *God of War*:** menú inicial sentado en primera persona; al comenzar, levantarse sin corte frente al primer coche encargado.
- **Un vehículo base (sedán)** entrando y estacionándose en la bahía.
- **Ciclo mecánico completo:**
  - Gato hidráulico con bloqueo para subir y liberación para bajar.
  - Birlos/tornillos físicos que se aflojan/aprietan y pueden caerse o perderse.
  - **Rueda pegada al buje:** despegar con patada, martillo/mazo y/o aceite/agua.
  - Desmontaje del neumático del rin con riesgo de romper **sensor TPMS** según tipo de rin.
  - **Diagnóstico real:** fugas en banda, orilla/talón, válvula y centro de válvula; hoyos diminutos vs. notorios; **daños irreparables** (protuberancia/bola lateral, llanta quebrada/dispareja, rajadura mínima/parcial/total); **falsos positivos** (daño sin fuga, llanta guardada mucho tiempo, vibración por deformación).
  - Soluciones sin bloqueo: reparar (tapón, parche, parche-hongo) o cambiar (nueva, usada, reacondicionada).
  - Calibración de presión de aire y montaje final.
- **Tutorial diegético:** arranque en entorno estilo *Half-Life* + **tablero físico interactivo en pared estilo *GTA V*** con mosaico seleccionable (gato, llave/pistola, TPMS, diagnóstico) que se actualiza con lo que tienes.

**Dependencias:** Fase 0 completa.

**Criterios de salida (Definition of Done):**
- Se puede completar de principio a fin el ciclo de un sedán tanto haciendo todo bien como aplicando malas prácticas (sin bloqueos).
- Todos los casos de diagnóstico (fugas, daños irreparables, falsos positivos y TPMS) tienen pruebas automáticas en GdUnit4.
- Tablero físico funcional con teclado/mouse y mando, sin ningún modal bloqueante.
- Validación manual del *game feel* de movilidad, rueda pegada y herramientas.

---

## Fase 2 — Clientes Vivos y Consecuencias

**Objetivo:** que las decisiones técnicas y morales del jugador tengan eco social, económico y emocional a través de NPCs con personalidad.

**Alcance:**
- **Sistema de personalidad y emociones:** rasgos (pasivo, bipolar, enojón, calmado, apático, etc.) y estado emocional inicial variable que cambia según el trabajo y el trato.
- **Diálogos y "mañas" desbloqueables:** conversaciones con opciones de respuesta que el jugador va desbloqueando al hablar con NPCs.
- **Clientes frecuentes** (buenos y problemáticos) con memoria de trabajos previos.
- **Consecuencias diferidas:** clientes que regresan contentos o furiosos si una reparación falla días después; reacciones diferenciadas ante errores (p. ej. romper un sensor TPMS).
- **PC del taller básica:** consulta de reseñas, historial de trabajos y finanzas elementales.

**Dependencias:** Fase 1 completa.

**Criterios de salida (Definition of Done):**
- Dos clientes con distinta personalidad reaccionan de forma verificablemente distinta ante el mismo error o éxito.
- Las consecuencias diferidas se prueban en simulación acelerada con GdUnit4.
- Al menos un conjunto inicial de "mañas" se desbloquea conversando y cambia opciones disponibles en diálogos posteriores.

---

## Fase 3 — Economía, Taller por Slots y Sabotaje

**Objetivo:** construir el bucle de gestión a mediano plazo (dinero, mejoras, jornadas, presión fiscal y juego sucio).

**Alcance:**
- **Jornadas diarias + horas extra voluntarias:** cierre de día opcional; seguir de noche aumenta ingresos/urgencias y prepara la activación de riesgos nocturnos.
- **Impuestos cada 7 días:** botón único en la PC el día correspondiente; multas por olvido y seguimiento de incumplimientos hacia expropiación.
- **Edición del taller por slots preestablecidos:** desbloquear y asignar oficina, baño, nuevas bahías, almacenamiento y herramientas mejoradas.
- **Progresión del suelo y decoraciones reactivas:** pasar de cemento con imperfecciones (que afecta movilidad/rodado) a suelo antideslizante; muebles, asientos, juegos y figuras con las que los NPCs interactúan.
- **Baño:** servicio de comodidad/reputación para clientes + necesidad espaciada y poco intrusiva del protagonista estilo *Death Stranding*.
- **Publicidad (inspirada en Isla Dondoko):** inversión en visibilidad y atractivo para atraer más y mejores clientes.
- **Sabotaje con clavos + mapa de tráfico dinámico:** recolectar clavos extraídos, consultar flujo de tráfico variable por hora y por día, lanzarlos en la calle asumiendo riesgo de ser descubierto.

**Dependencias:** Fase 2 completa.

**Criterios de salida (Definition of Done):**
- Ciclo completo de 7+ días jugable de forma estable (jornadas, horas extra, pago/impago de impuestos).
- Mejorar el suelo cambia de forma medible y perceptible la física del taburete y las llantas rodando.
- El mapa de tráfico dinámico influye en el riesgo de detección y en la llegada de clientes pinchados, cubierto con tests de simulación.

---

## Fase 4 — Vida del Barrio, Variedad Urbana y Seguridad

**Objetivo:** enriquecer la variedad diaria del taller urbano con nuevos vehículos, riesgos nocturnos, eventos sociales y humor del mundo.

**Alcance:**
- **Variedad de vehículos urbanos:** motos, SUV y camionetas con distintas técnicas de desarme y esfuerzo.
- **Seguridad y riesgos nocturnos:** pérdida de piezas, robos y asaltos ligados a las horas extra; compra e instalación de cámaras, alarmas antirrobo y alarmas contra incendios.
- **Eventos aleatorios y chismes:** visitantes que pasan a charlar/contar chismes que se conectan con diálogos y mañas de clientes.
- **Referencias modernas:** pósters, sonidos desde la calle, diálogos y contenido en la PC del taller.
- **Minijuegos alternos:** actividades secundarias en el taller (p. ej. ordenar neumáticos arruinados).

**Dependencias:** Fase 3 completa.

**Criterios de salida (Definition of Done):**
- Al menos 3 nuevas clases de vehículos urbanos con técnicas de desarme diferenciadas y probadas.
- El riesgo de robo solo se activa en horas extra y se mitiga verificablemente con sistemas de seguridad.
- Sistema de chismes integrado con el desbloqueo de opciones de diálogo.

---

## Fase 5 — Automatización, Historia y Modos Extras

**Objetivo:** cerrar la experiencia completa de campaña (automatización, historia y finales) y añadir modos de alta rejugabilidad.

**Alcance:**
- **Personal contratado (IA clásica):** empleados con rutinas, prioridades y órdenes directas (sin LLM) capaces de cubrir estaciones y automatizar el flujo del taller.
- **Historia principal y finales:** desarrollo de la narrativa definitiva (partiendo del borrador en `vision.md`), **final bueno** (automatización + meta) y **finales malos** (descubierto por sabotaje; expropiación por Hacienda).
- **Modos de juego:**
  - *Modo Relajado* (sin presión ni penalizaciones fuertes).
  - *Modo Competitivo* (competencia directa contra talleres rivales).
  - *Modo Pits F1* (parada en boxes rápida y frenética).

**Dependencias:** Fase 4 completa.

**Criterios de salida (Definition of Done):**
- Un empleado IA puede ejecutar una rutina completa sin atascarse ni romper el estado de un neumático en curso.
- Todos los finales (bueno y malos) son alcanzables y verificables.
- Los modos Relajado, Competitivo y Pits F1 son seleccionables y jugables de principio a fin.

---

## Fase 6 — Expansión *(Futuro)*

**Objetivo:** escalar el juego más allá del primer local urbano y abrir el juego a multijugador.

**Alcance:**
- **Compra de propiedades / nuevos locales:** talleres de mayor escala preparados para buses, camiones de carga (pequeña, mediana, grande), tractores y maquinaria pesada tipo Caterpillar (con patio/nave y equipo auxiliar para llantas gigantes).
- **Cooperativo vía Steam (GodotSteam):** juego en red sobre la simulación desacoplada, evitando caer en *friendslop*.

**Dependencias:** Fase 5 estable.

---

## Siguiente paso sugerido

Una vez revisados `docs/vision.md` y `docs/roadmap.md`, el paso natural es redactar las **especificaciones de la Fase 0** en `docs/specs/fase-0/` (arquitectura de escenas, máquina de estados, `Interactable`, capas de colisión y configuración de GdUnit4) antes de escribir código nuevo.
