# Contrato de Medidas de Assets 3D (Pack 1 — Arcilla)

> Fuente de verdad generada por `art/blender/scripts/generate_pack_1.py` (Blender `5.3.1`) y volcada en [metrics.json](../../art/blender/metrics.json).
> Todas las coordenadas están expresadas en **metros** y en el sistema de ejes de **Godot 4** (`+X` derecha, `+Y` arriba, `+Z` frente).

---

## 1. Estándares compartidos (intercambiabilidad de piezas)

Cualquier neumático, rin, birlo o buje urbano que se modele a futuro debe respetar estas cotas para encajar sin desalineaciones:

| Parámetro | Valor | Referencia práctica |
|---|---:|---|
| Radio exterior del neumático (`TIRE_OUTER_RADIUS`) | `0.330 m` | Diámetro `0.660 m` (equiv. `205/60 R16`) |
| Radio de talón / asiento (`TIRE_BEAD_RADIUS`) | `0.205 m` | Rin `16"` |
| Ancho de sección del neumático (`TIRE_WIDTH`) | `0.220 m` | Flancos abombados hasta `±0.112 m` (`0.224 m`) |
| Radio exterior de labio del rin (`RIM_RADIUS`) | `0.208 m` | Ancho del barril `0.196 m` (`-0.098` a `+0.098`) |
| Cantidad de birlos (`LUG_COUNT`) | `5` | Ángulos `0°, 72°, 144°, 216°, 288°` |
| Círculo de birlos (`PCD`) | `0.1143 m` | Estándar `5×114.3 mm` (`R_pcd = 0.05715 m`) |
| Plano de asiento de birlos en rin (`LUG_SEAT_X`) | `-0.082 m` | Cara exterior `-X` (rueda izquierda) |
| Tuerca hexagonal entre caras (`LUG_AF`) | `0.024 m` | `24 mm` (ligeramente robustecida para lectura 1P) |
| Largo total del birlo (`LUG_LENGTH`) | `0.034 m` | Pivote en `x = 0`, cuerpo hacia `-X` (`0` a `-0.034`) |

---

## 2. Dimensiones reales (Bounding Box evaluado en Godot)

| Asset | Archivo `.glb` | Archivo editable `.blend` | Tamaño Godot `(X, Y, Z)` m |
|---|---|---|---|
| **Neumático urbano** | `assets/models/tires/tire_urban.glb` | `art/blender/blend/tire_urban.blend` | `0.224 × 0.660 × 0.660` |
| **Rin 5 radios** | `assets/models/rims/rim_5spoke.glb` | `art/blender/blend/rim_5spoke.blend` | `0.196 × 0.416 × 0.416` |
| **Rin acero estampado** | `assets/models/rims/rim_steel.glb` | `art/blender/blend/rim_steel.blend` | `0.196 × 0.416 × 0.416` |
| **Birlo hexagonal** | `assets/models/hardware/lug_hex.glb` | `art/blender/blend/lug_hex.blend` | `0.034 × 0.0264 × 0.0277` |
| **Birlo de seguridad** | `assets/models/hardware/lug_lock.glb` | `art/blender/blend/lug_lock.blend` | `0.034 × 0.0270 × 0.0270` |
| **Sedán compacto** | `assets/models/vehicles/sedan_body.glb` | `art/blender/blend/sedan_body.blend` | `2.000 × 1.480 × 4.420` |

> **Nota sobre el sedán:** batalla (*wheelbase*) `2.560 m`, trocha (*track*) `1.660 m` (`x = ±0.830 m`), altura de eje `0.330 m`, altura libre al suelo `0.220 m` y radio de paso de rueda hueco `0.385 m` (`55 mm` de holgura alrededor de la llanta).

---

## 3. Coordenadas exactas de Sockets (para mecánicas)

### 3.1 Rines (`rim_5spoke` y `rim_steel`) — espacio local de la rueda
Sirven para apuntar/quitar cada birlo individualmente con la llave y para ubicar el sensor TPMS al desmontar la llanta:

| Socket | `X` (m) | `Y` (m) | `Z` (m) | Uso mecánico |
|---|---:|---:|---:|---|
| `Socket_Lug_0` | `-0.08200` | `0.05715` | `0.00000` | Birlo 0 (`0°`) |
| `Socket_Lug_1` | `-0.08200` | `0.01766` | `0.05435` | Birlo 1 (`72°`) |
| `Socket_Lug_2` | `-0.08200` | `-0.04624` | `0.03359` | Birlo 2 (`144°`) |
| `Socket_Lug_3` | `-0.08200` | `-0.04624` | `-0.03359` | Birlo 3 (`216°`) |
| `Socket_Lug_4` | `-0.08200` | `0.01766` | `-0.05435` | Birlo 4 (`288°`) |
| `Socket_TPMS` | `-0.02500` | `0.17500` | `0.00000` | Posición interna del sensor TPMS en el barril |

### 3.2 Neumático (`tire_urban`) — espacio local de la rueda
| Socket | `X` (m) | `Y` (m) | `Z` (m) | Uso mecánico |
|---|---:|---:|---:|---|
| `Socket_Valve` | `-0.09500` | `0.19000` | `0.00000` | Posición de la válvula / centro de válvula (diagnóstico de fugas e inflado) |

### 3.3 Sedán (`sedan_body`) — espacio local del vehículo
| Socket | `X` (m) | `Y` (m) | `Z` (m) | Uso mecánico |
|---|---:|---:|---:|---|
| `Socket_Wheel_FL` | `-0.83000` | `0.33000` | `1.28000` | Eje delantero izquierdo (cara rin hacia `-X`) |
| `Socket_Wheel_FR` | `0.83000` | `0.33000` | `1.28000` | Eje delantero derecho (rotar `180°` en `Y`) |
| `Socket_Wheel_RL` | `-0.83000` | `0.33000` | `-1.28000` | Eje trasero izquierdo (cara rin hacia `-X`) |
| `Socket_Wheel_RR` | `0.83000` | `0.33000` | `-1.28000` | Eje trasero derecho (rotar `180°` en `Y`) |
| `Socket_Jack_FL` | `-0.82000` | `0.21500` | `0.72000` | Pestaña de apoyo del gato hidráulico delantero izquierdo |
