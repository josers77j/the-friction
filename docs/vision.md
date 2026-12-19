# Visión de Diseño — Taller de Neumáticos (Título por definir)

> Documento rector vivo para desarrollo guiado por especificaciones (SDD). Describe los pilares, sistemas, sinergias e ideas del juego antes de especificar cada fase.

---

## 1. Resumen y Propuesta de Valor

Un simulador sistémico de taller de neumáticos en primera persona con humor de barrio y un arranque emotivo. Está diseñado para disfrutarse **en solitario** —con expansión futura a cooperativo vía Steam— sin depender de que el jugador invente su propia diversión (*anti-friendslop*): las situaciones, el caos y las decisiones morales emergen de los propios sistemas del juego.

El jugador empieza desde cero en un local precario con herramientas básicas, aprende el oficio paso a paso y hace crecer su negocio hasta automatizarlo (o arruinarlo por malas prácticas).

- **Motor y lenguaje:** Godot 4.7+ con GDScript con tipado estático.
- **Metodología:** SDD (especificaciones en `docs/specs/` antes de implementar), pruebas automáticas de simulación y revisión/prueba manual de sensaciones (*game feel*).
- **Arte y assets:** combinación de assets gratuitos unificados visualmente y assets propios creados sin IA generativa.

---

## 2. Pilares de Diseño

1. **Libertad sistémica (nunca bloquear al jugador):** el juego no impide hacer algo "mal". Puedes desobedecer lo que pide el cliente, reparar a ciegas, usar llantas de dudosa procedencia o dejar un trabajo mal hecho pero funcional.
2. **Consecuencias diferidas en lugar de prohibiciones:** las decisiones malas o riesgosas no muestran un mensaje de "acción no permitida"; generan resultados posteriores (el cliente vuelve enojado, reseñas malas, multas, robos o finales malos).
3. **Dinámicas generadas por el juego (anti-friendslop):** clientes con personalidad, falsos positivos, clima/tráfico dinámico, impuestos, horas extra riesgosas y chismes crean tensión e historias incluso jugando solo.
4. **Primera persona táctil y con cuerpo:** las manos son la interfaz. La movilidad refleja el peso, la inercia y el entorno (taburete con ruedas, rodar neumáticos, cargar y posicionar en máquinas). Lo tosco aparece solo cuando es contextual y aporta al humor o al riesgo.
5. **Tutorial diegético sin modales:** nada de pantallas emergentes bloqueantes ni guías intrusivas. Inicio continuo sin cortes de cámara (estilo *God of War*), aprendizaje natural en el entorno (estilo *Half-Life*) y un tablero físico interactivo en la pared (estilo preparación de golpes de *GTA V*).
6. **Simulación separada de la presentación:** toda regla de negocio (daños, reparaciones, economía, personalidades, consecuencias) vive en lógica pura testeable sin abrir escenas 3D, dejando la puerta abierta a tests rápidos y futuro multijugador.

---

## 3. Sistemas del Juego

### 3.1 Oficio físico y mecánicas de neumáticos
El ciclo de trabajo es detallado y físico, con múltiples formas de resolver un mismo problema:

- **Levantamiento y desmontaje de rueda:**
  - **Gato hidráulico:** tiene mecanismo físico de bloqueo para levantar y giro/liberación para bajar.
  - **Birlos / tornillos:** se aflojan y quitan uno por uno con llave o pistola de aire; pueden caerse y perderse si no se cuidan.
  - **Rueda pegada al buje:** algunos vehículos traen la rueda oxidada/pegada aun tras quitar todos los birlos. Soluciones combinables:
    - *Patada* (gratis, requiere varios golpes; más esfuerzo y riesgo cómico si el gato quedó mal puesto).
    - *Martillo / mazo* (más efectivo y rápido).
    - *Aceite penetrante o agua* (afloja el óxido y facilita despegarla).
- **Desarme del neumático y técnicas:**
  - Distintos tipos de neumáticos requieren distintas técnicas de desarme: algunos salen con facilidad, otros requieren un proceso simultáneo o ayuda, y otros exigen mayor esfuerzo o herramientas específicas.
  - **Sensores de presión (TPMS):** ciertos rines llevan sensor interno. El tablero del taller indica en qué tipos de rin se ubica para despegar y desarmar con cuidado. Romperlo implica pérdida económica y una reacción del cliente que varía según su personalidad (puede enfurecerse, molestarse o darle igual si sus demás sensores ya no servían).
- **Diagnóstico real y falsos positivos:**
  - **Tipos de fuga:** hoyo diminuto (apenas silba/burbujea), hoyo notorio, fuga en la orilla/talón del rin, válvula dañada o centro/obús de la válvula.
  - **Daños sin reparación (requieren cambio):** protuberancia o "bola" lateral (hernia), llanta quebrada/dispareja (un lado hundido y otro sobresalido, causando vibración), rajadura mínima, parcial o total.
  - **Falsos positivos:** daños visibles que *no* fugan aire; llantas que estuvieron guardadas mucho tiempo (desinfladas o deformadas sin pinchazo); clientes que reportan "movimiento raro" cuya causa no es fuga sino deformación.
- **Reparación, reemplazo y calibración:**
  - Opciones de reparación (tapón/mecha, parche, parche-hongo) o cambio por neumático **nuevo**, **usado** o **reacondicionado** (de dudosa procedencia, muy barato).
  - Si un neumático no tiene reparación, se puede solicitar/proponer el cambio (o que se dispare la conversación correspondiente), sin bloquear la decisión final del jugador.
  - **Calibración de aire:** ajuste de presión acorde al vehículo y neumático.

### 3.2 Movilidad acorde
- Movimiento en primera persona ajustado desde la Fase 1: caminar con peso, taburete con ruedas e inercia, rodar neumáticos directamente, cargarlos y posicionarlos físicamente en el vehículo o en las máquinas (sin inventario mágico).

### 3.3 Inicio continuo y Tutorial diegético
- **Menú inicial sin cortes (estilo *God of War*):** la primera vez, el menú es una vista en primera persona del protagonista sentado en una silla observando el taller. Al iniciar partida, se levanta sin corte de cámara y tiene enfrente el primer encargo: el coche de un dueño que se lo dejó mientras hacía un mandado y la llanta lista para familiarizarse con el oficio.
- **Tablero físico del taller (estilo tablero de golpes de *GTA V*):**
  - Ubicado en la pared del taller; nunca abre modales que pausen el juego.
  - Muestra fotos/esquemas de acciones con notas de teclas/botones (actualizables a teclado o mando).
  - Se actualiza dinámicamente conforme el jugador compra herramientas o mejoras.
  - Incluye un mosaico inferior seleccionable para inspeccionar en detalle cada tema: bloqueo/bajada del gato, pistola de aire vs. llave, rines con sensor TPMS, formas de diagnosticar fugas y falsos positivos.

### 3.4 Vehículos y progresión de escala
- **Taller inicial (vehículos urbanos):** sedanes, SUV, motos y camionetas.
- **Expansión futura (ligada a compra de propiedades/locales grandes):** buses, camiones de carga pequeña, mediana y grande, tractores y maquinaria pesada tipo Caterpillar (requiriendo espacio exterior/nave amplia y maquinaria auxiliar para manipular llantas de gran tonelaje).

### 3.5 Clientes, Personalidad, Diálogos y "Mañas"
- **Personalidad y estado emocional:** los NPCs tienen rasgos definidos (pasivo, bipolar, enojón, calmado, apático, etc.) y llegan en un estado emocional inicial (enojado, feliz, neutro) que evoluciona según el trato y el resultado del trabajo.
- **Clientes frecuentes:** tanto buenos (fieles, recomiendan, pagan bien) como problemáticos.
- **Autonomía en el servicio:** algunos clientes exigen un trabajo específico; otros te dejan elegir según su personalidad.
- **Diálogos con "mañas" desbloqueables:** el jugador va desbloqueando nuevas opciones de respuesta a medida que conversa con NPCs y escucha chismes (labia, excusas, consejos de calle, referencias a sucesos del barrio).

### 3.6 Economía, Jornadas, Horas Extra e Impuestos
- **Flujo económico:** ingresos por servicios y venta de llantas; gastos en mejoras del local, herramientas, mobiliario, decoraciones, personal, seguridad y publicidad.
- **Publicidad:** inspirada en la Isla Dondoko de *Yakuza: Like a Dragon* (invertir en atractivo, difusión y visibilidad para elevar el flujo y calidad de clientes).
- **Jornadas diarias + horas extra voluntarias:**
  - El juego avanza por jornadas. Al terminar la jornada normal, el jugador decide si cerrar el día o **continuar en horas extra (noche)**.
  - En jornada normal no ocurren robos ni asaltos; en horas extra el incentivo económico es mayor (clientes urgentes), pero aumenta progresivamente el índice de robos y asaltos.
- **Impuestos cada 7 días:**
  - Mecánica directa y sin formularios pesados: un botón en la PC del taller el día correspondiente.
  - Si se olvida o se ignora en la fecha, cae multa. Acumular incumplimientos puede desembocar en un **final malo donde Hacienda expropia el taller**.

### 3.7 Taller por slots, Decoraciones reactivas y Baño
- **Edición por slots preestablecidos:** zonas definidas para instalar o mejorar oficina, baño, bahías de trabajo, almacén y mobiliario.
- **Progresión física del suelo:** desde cemento roto con imperfecciones (afecta el rodado y el taburete) hasta suelo fino antideslizante.
- **Decoraciones interactivas y reactivas:** los NPCs no solo las miran; interactúan con asientos, juegos, figuras y hasta figuras gigantes llamativas, y comentan los cambios del taller.
- **Baño:**
  - Principalmente un servicio para clientes (aumenta comodidad, paciencia y reputación; no tenerlo o descuidarlo resta).
  - El protagonista también puede usarlo y beber agua, con un ritmo espaciado y no intrusivo (estilo *Death Stranding*): aparece tras bastante rato como detalle cómico, nunca como un estorbo constante.

### 3.8 Sabotaje y Tráfico Dinámico
- El jugador puede conservar los clavos extraídos de neumáticos ponchados y tirarlos personalmente en zonas de la calle para generar clientes.
- **Mapa/indicador de tráfico dinámico:** muestra niveles de tráfico (*lleno / medio / bajo / casi nulo*) que varían durante el día y cambian según el tipo de día (días siempre saturados vs. días tranquilos).
- **Riesgo/recompensa:** aprovechar momentos de tráfico bajo para no ser visto antes de que suba el flujo; abusar o ser descubierto conduce a multas graves o a un **final malo**.

### 3.9 Seguridad y Riesgos
- Riesgo de perder piezas/herramientas y sufrir robos o asaltos (especialmente al trabajar horas extra).
- Contramedidas comprables: cámaras de seguridad, alarmas contra robo y alarmas contra incendios.

### 3.10 Personal IA y Cooperativo
- **Personal contratado:** IA clásica de videojuegos (máquinas de estado, rutinas, prioridades y órdenes directas; sin LLM) inspirada en juegos de gestión de recursos para aligerar la carga hasta lograr automatizar el taller.
- **Cooperativo (futuro):** vía Steam (GodotSteam), aprovechando la separación entre simulación y entrada.

### 3.11 Eventos aleatorios, Chismes y Referencias modernas
- **Eventos y chismes:** NPCs que pasan solo a charlar o contar chismes del barrio o del propio taller; esa información habilita interacciones y opciones de diálogo con otros clientes.
- **Referencias modernas:** memes y sucesos actuales integrados de forma natural en pósters, sonidos provenientes de la calle, líneas de NPCs y la computadora del taller.

### 3.12 Modos de juego y Minijuegos alternos
- **Modo Relajado:** sin presión de reloj ni penalizaciones agresivas.
- **Modo Competitivo:** rivalidad frente a otros talleres.
- **Modo Pits F1:** experiencia tipo parada en boxes de Fórmula 1 enfocada en velocidad y precisión para dar diversidad.
- **Minijuegos alternos:** actividades secundarias dentro del taller (p. ej. ordenar/apilar neumáticos arruinados de cierta forma).

---

## 4. Matriz de Sinergias (Cómo conviven las mecánicas)

| Sistema A | Sistema B | Interacción emergente |
|---|---|---|
| **Suelo del taller** | **Movilidad y física** | Cemento roto desvía llantas rodando y frena el taburete; suelo antideslizante mejora control y evita resbalones con agua jabonosa. |
| **Diagnóstico y falsos positivos** | **Personalidad y reputación** | Detectar una llanta quebrada o guardada gana clientes frecuentes; parchar un falso positivo genera quejas o reseñas malas según personalidad. |
| **Horas extra nocturnas** | **Seguridad e impuestos (día 7)** | La presión de juntar dinero para el día 7 incentiva quedarse de noche, lo que activa el riesgo de robos y da valor real a cámaras y alarmas. |
| **Clavos y sabotaje** | **Tráfico dinámico y finales** | Tirar clavos en horas tranquilas atrae clientes al subir el tráfico; pasarse de listo o ser visto dispara multas y el final malo. |
| **Chismes (eventos)** | **Diálogos y mañas** | Charlar con visitantes desbloquea opciones de respuesta y chismes reutilizables con clientes reales. |
| **Baño y decoraciones** | **Clientes frecuentes y publicidad** | Un taller cómodo y vistoso (estilo Dondoko) mejora el humor de entrada de los NPCs y amortigua pequeños errores. |

---

## 5. Historia y Finales *(Borrador / WIP — sujeto a cambios)*

> **Nota:** Esta premisa es provisional y puede cambiar por completo cuando se detalle la narrativa.

- **Premisa borrador:** el protagonista tuvo una pelea con su pareja, quien se marchó con su hijo. Empieza desde cero con un taller modesto y la meta de juntar dinero suficiente para comprar una casa y poder volver a pedir perdón.
- **Final bueno:** lograr automatizar el taller (personal operando con rutinas y negocio estable) y alcanzar la meta económica/personal.
- **Finales malos:**
  - *Sabotaje descubierto:* multa grave / clausura por ser atrapado tirando clavos en la calle.
  - *Expropiación fiscal:* Hacienda embarga/expropia el taller por acumular impagos de impuestos cada 7 días.

---

## 6. Ideas Candidatas (Backlog por evaluar)

Ideas surgidas durante el diseño que encajan con el tono del juego y quedan guardadas para decidir más adelante en qué fase entran (o si se descartan):

1. **Prueba de oído y ruido ambiente:** acercar la cabeza para escuchar fugas diminutas; si la radio del taller está alta o pasa ruido por la calle, hay que bajar el volumen.
2. **Autopsia del pinchazo:** extraer objetos variados (grapas, llaves, anillos perdidos, o clavos propios tirados el día anterior) que disparen micro-eventos.
3. **Reciclaje creativo de llantas muertas:** convertir neumáticos inservibles acumulados en asientos, macetas o el clásico muñeco gigante de llantas en la entrada.
4. **Patada de confianza y reventón por sobreinflado:** patear la llanta para tantear presión "a ojo"; inflar de más una llanta con hernia lateral provoca un reventón cómico.
5. **Birlo barrido y birlo de seguridad sin dado:** requiere extractor especial o solución chapucera (palanca / dejar 4 de 5 birlos).
6. **Grabaciones de cámaras con karma retardado:** identificar al ladrón en la grabación de la PC y que días después aparezca como cliente en tu taller.
7. **Fiado y trueque vecinal:** clientes frecuentes pagan con café/comida o materiales, o piden fiado con riesgo de morosidad según personalidad.
8. **Clima con impacto físico/económico:** lluvia (baches ocultos → más llantas quebradas y piso resbaloso) y calor extremo (más presión/reventones y más sed).
9. **PC del taller como ventana al barrio:** reseñas con capturas cómicas, grupo vecinal de chismes y mercado de llantas de segunda mano de origen dudoso.

---

## 7. Lineamientos Técnicos y de Producción

- **Motor:** Godot 4.7+ (GDScript con tipado estático).
- **Flujo SDD:** ninguna mecánica entra a código sin spec previa en `docs/specs/` y criterios de aceptación verificables.
- **Calidad:** tests automáticos en modo headless (GdUnit4) para toda la simulación + checklists manuales para el *game feel*.
- **Control de cambios:** revisión manual por diffs en Git; el usuario valida y realiza los commits.
