# Cambios de GroundKit

## 0.7.0

- **Anillos de lluvia en los charcos:** `SoftGround3D.rain`, de 0 a 1. Cada gota hace uno, y tuerce también lo que el agua refleja. Se ven hasta `detail_reach_m`, y se apagan donde serían más finos que un píxel. Cambia en el momento.
- **Tests:** 23. En el lab, `checks/rain_check.gd` mira lo que se dibuja.

Qué actualizar: nada.

## 0.6.0

- **Una ola que corre por el suelo:** `SoftGround3D.show_wave(center, radius, height, width)` lo levanta donde está la cresta, con su agua. Solo se ve: ni lo que está parado encima ni la colisión se mueven. Se llama en cada cuadro mientras corre, y con `height` en 0 al terminar.
- **Tests:** 22.

Qué actualizar: nada.

## 0.5.0

- **Reflejos más baratos:** `reflection_steps` en `SoftGround3D` (24, de 4 a 64) dice en cuántos pasos busca el agua lo que refleja. Con menos cuesta menos, se pierde lo fino, como los troncos lejanos, y los bordes quedan con grano. Cambia en el momento, para una opción gráfica.
- **Tests:** 21.

Qué actualizar: nada.

## 0.4.0

- **Reflejos en los charcos**, en `SoftGround3D`: `water_reflections`, apagado. El agua muestra lo que la cámara ve alrededor (árboles, paredes, un fuego, quien pasa), y donde no hay nada en pantalla sigue reflejando el cielo. Solo se dibuja de nuevo el agua: cuesta mucho menos que los reflejos del `Environment` (`ssr_enabled`), que paga toda la pantalla.
- El shader del suelo pasó a `soft_ground.gdshaderinc`, que comparten el suelo y su agua. El suelo se ve igual que antes, píxel a píxel.
- **Tests:** 21.

Qué actualizar: nada.

## 0.3.0

- **Arreglado: las huellas salían dadas vuelta**, con los dedos hacia atrás. Ahora el frente de cada marca va hacia donde se camina. Si habías girado una imagen tuya para compensarlo, volvela a poner con el frente hacia arriba.
- `SoftGround3D.marks`: las marcas del suelo, con `count()`, `clear()` y `near(at)`. Reemplaza a `clear_marks()` y `mark_count()`.
- `GroundSteps3D.ground`: qué suelo pisa, para las escenas con más de uno.
- Aviso en el editor cuando el proyecto usa Compatibility, que no puede dibujar este suelo.
- Un icono para cada clase.
- **Tests:** 19.

Qué actualizar: `ground.clear_marks()` pasa a `ground.marks.clear()` y `ground.mark_count()` a `ground.marks.count()`.

## 0.2.0

- `set_shade(image)`: oscurece el suelo al pie de lo que tiene encima (pasto, árboles, paredes). Es la sombra de contacto, y no cuesta sombras reales.
- `shade_feet(places, radii)`: suma a esa sombra el pie de cada árbol, poste o roca.
- La humedad va por manchones: una capa mojada ya no brilla pareja, y se lee también cuando le llega poca luz.
- Arreglado: con suavizado temporal (TAA, FSR 2, MetalFX) el suelo titilaba al caminar, porque el salto de la malla se tomaba como movimiento.

## 0.1.0

- Primera versión: `SoftGround3D` (el suelo), `GroundLayer` (barro, arena y nieve de muestra), `GroundMark` (borcego, pie descalzo y redonda), `GroundSteps3D` (las huellas de quien camina), marcas que aparecen de a poco, charcos, un ejemplo con tres superficies y tests.
