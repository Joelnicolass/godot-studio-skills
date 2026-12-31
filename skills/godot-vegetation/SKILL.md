---
name: godot-vegetation
description: >-
  Hacer árboles, arbustos y bosques 3D fotorrealistas: cuando el bosque «parece un juego», los
  árboles son chupetines o caños, las copas se ven ralas, grises, chatas o de plástico, las hojas no
  se mueven o el fondo parece acuarela. Addon TreeKit: saca ramas enteras de un escaneo CC0 y hace
  crecer con Blender árboles que las llevan en las puntas, sólidos, con shaders de hojas y corteza
  (luz que atraviesa, viento, noche); con botones en el editor, por consola o fuera de Godot. Usar
  para hacer un árbol, un arbusto, una selva, follaje, tree generator, foliage shader o /add-trees.
  Plantar y dibujar miles, o árboles ya hechos: godot-prop-kit; fotos para lo muy lejano,
  godot-impostor-kit; pasto y viento, godot-grass-kit; rocas y muebles, godot-infinigen. No es para
  low poly ni pixel art.
---

# Godot — vegetación que pasa por una foto

Un bosque convence por **estructura** antes que por textura: troncos altos, varias capas detrás, la copa fuera de cuadro y los costados cerrados. Después viene la **luz** (el sol atraviesa las hojas) y recién ahí el detalle.

| Archivo | Cuándo |
|---|---|
| Este | Siempre: el método y las reglas |
| [recipes.md](recipes.md) | Al armarlo: cada paso, sus números de arranque y cómo se arruina |
| [discarded.md](discarded.md) | **Antes de proponer algo**: lo que ya se probó y no anduvo |
| [code/](code/) | Los shaders que unen TreeKit con GrassKit e ImpostorKit: [leaves_in_kits](code/leaves_in_kits.gdshader) y [bark_in_kits](code/bark_in_kits.gdshader), con [lo que comparten](code/tree_in_kits.gdshaderinc), y [far_trees](code/far_trees.gdshader) para las fotos lejanas |

Los programas y los shaders son del addon **TreeKit** (`addons/tree_kit/`); esta skill es el método. Referencia: `addons/tree_kit/README.md`, con cada número y cada paso. Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project tree_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Hace falta Blender 4.2 o más nuevo para hacer los árboles, no para jugar. Pedido acotado: `/add-trees`.

**Preguntá antes de bajar algo:** qué modelos, de dónde y cuánto pesan (de 5 a 220 MB cada uno). Y antes de hacer árboles, si no alcanza con los ocho que trae [PropKit](../godot-prop-kit/SKILL.md).

## 1. Primero, mirar

1. **Una foto del lugar de verdad al lado de la captura**, las dos en gris y del mismo tamaño. Es lo que ordena todo lo demás.
2. **La captura, como la ve quien juega:** entrando por el menú, con sus opciones gráficas y en movimiento. Un cuadro elegido en calidad máxima miente.
3. **Lo que delata al juego, de mayor a menor.** Casi siempre en este orden: forma de los árboles, falta de plantas entre el piso y las copas, niebla y luz, piso parejo, resolución.
4. **La estructura se prueba antes de modelar.** Cambiá la mezcla y la altura con lo que haya, solo en memoria, y mirá si el bosque aparece. Eso dice qué modelo falta. No se entrega: es una prueba.

## 2. Reglas

1. **La altura se modela, no se estira.** Un árbol bajo escalado a lo alto tiene copa de sauce, y se nota al instante.
2. **Las ramas crecen; las hojas van en las puntas.** Nada de masas de hojas pegadas a un palo.
3. **Las hojas son fotos de ramas enteras**, sacadas de un escaneo. Cada una cuesta cuatro triángulos.
4. **Las normales son del gajo, no de la tarjeta.** Con la normal de cada tarjeta la copa titila; con una sola esfera para toda la copa, es un globo.
5. **La luz atraviesa las hojas.** Sin eso, a contraluz quedan grises o negras, y es lo primero que se ve mirando para arriba.
6. **El color es el de la foto.** No lo apagues en el material para que quede bien de noche: de noche se apaga con la hora (`night`).
7. **El viento en tres escalas:** el árbol se inclina, la rama se dobla según su peso pintado, y cada hoja tiembla por su cuenta. Madera y hojas leen el mismo viento: el material que quede afuera se queda quieto y se despega.
8. **Que entre la luz.** Un bosque tupido tapa la luna y mata el contraluz. Se abre el espaciado, no se sube la luz.
9. **Vale si se sostiene sin filtros.** De día, de noche, con el postproceso y sin él.
10. **Los modelos viejos no se borran:** dejan de plantarse.

## 3. El método

Una persona usa los botones del `TreeRecipe`. Un agente hace lo mismo sin abrir el editor:

```bash
godot --headless --path <juego> --import     # recién copiado el addon: sin esto no se conoce TreeRecipe
python3 addons/tree_kit/blender/fetch_scans.py /fuera/del/juego/scans 2k tree_small_02     # solo con OK
godot --headless --path <juego> --script res://addons/tree_kit/tools/make_trees.gd -- res://trees/forest.tres leaves
# mirá las láminas que nombra y escribí en `branches` de cada TreeScan los números elegidos (cómo, en el README del kit)
godot --headless --path <juego> --script res://addons/tree_kit/tools/make_trees.gd -- res://trees/forest.tres
godot --headless --path <juego> --import
```

`forest.tres` es un `TreeRecipe`: arrancá de `addons/tree_kit/examples/minimal/trees/grove.tres`. Sin escaneos anda igual, con las hojas del ejemplo: copiá su carpeta entera al juego y cambiá `folder`.

1. **Escaneos → ramas → lámina.** Cuatro especies por cuatro ramas alcanzan para un bosque; para empezar, dos.
2. **Tres o cuatro árboles y un arbusto o dos** con la misma lámina. Primero elegí la clase de bosque: en una selva, troncos altos y pelados; en una arboleda o un parque, árboles de 5 a 12 m, distintos entre sí ([receta 3](recipes.md)).
3. **Leé lo que dice Check** de cada uno, y corregí lo que avisa: copa rala, copa chata, tronco que se atraviesa.
4. **Cada uno solo, a la altura de los ojos**, con luz de costado: entero, el pie, y la copa desde abajo.
5. **En el bosque, a contraluz**, de noche y de día. `tools/look_at_trees.gd` del kit lo mide y guarda las fotos.
6. **Versión lejana, y los costados cerrados** ([recetas 7 y 8](recipes.md)). Recién ahí reemplaza a los de antes.
7. **Un video del viento.** En una foto no se ve.
8. **Medir:** milisegundos en los mismos lugares, antes y después; que se llegue a todos lados; chocar contra cada tipo.

## 4. Según lo que te digan

| Dicen | Suele ser | Probá |
|---|---|---|
| «Se nota que es un juego» | Copas a la vista, enteras y redondas | Troncos de 15 a 25 m, primera rama arriba de los 10 |
| «Parecen chupetines» | Hojas en una esfera | Hacer crecer las ramas: huecos y gajos desiguales |
| «Troncos como víboras» | Una onda pareja | Una curva larga, despareja, con un codo |
| «Las copas son grises, de plástico» | Color apagado, sin luz que atraviese, tarjetas muy grandes | Color de la foto, `see_through`, tarjetas de alrededor de 1 m |
| «La copa es rala» | Se ve más de un 20 % de cielo a través | Subir `full` ([receta 3](recipes.md)) |
| «Las copas son chatas» | Las normales miran para arriba | Volver a hacerlo crecer con TreeKit ([receta 5](recipes.md)) |
| «Las hojas se corren al moverse» | El suavizado temporal no sabe que se mueven | `TIME` en `vertex()` ([receta 6](recipes.md)) |
| «Verde flúor» | Mucha luz atravesando, o un tinte de más | `through_tint` hacia el verde y no hacia el amarillo; de noche, `night` |
| «Las hojas no se mueven» | El material no lee el viento, o solo gira la tarjeta entera | Regla 7 |
| «Se ve el horizonte entre los troncos» | El bosque termina donde terminan los árboles sólidos | Una franja de fotos y arbustos alrededor ([receta 8](recipes.md)) |
| «Las hojas parecen gigantes» | Una rama tan llena que se lee como una sola hoja | Otra rama de la lámina chica ([receta 1](recipes.md)) |
| «Las copas titilan de lejos» | La lámina se importó sin mipmaps | [Receta 4](recipes.md) |
| «El fondo parece acuarela» | Pocos píxeles por foto para un árbol tan alto | Menos lados y cada foto más grande: 4 cm por píxel o mejor |
| «De noche los de atrás brillan» | Las fotos lejanas usan otra luz | `far_trees.gdshader` ([receta 7](recipes.md)) |
| «Se perdió la luz» | Demasiados árboles | Regla 8 |

## 5. Listo cuando

- La captura al lado de la foto no se delata por la forma de los árboles.
- Se sostiene de día y de noche, con filtros y sin ellos, mirando de frente y para arriba.
- En el video, dos ramas vecinas no se mueven juntas, y la madera no se separa de las hojas.
- No se ve el cambio a la versión lejana caminando hacia un árbol.
- Se choca contra todos los tipos, y todos los lugares siguen siendo alcanzables.
- Cuesta lo mismo que lo que reemplazó, o menos.

## 6. Con los kits

Los árboles andan solos. Si el juego ya tiene estos kits, usalos; si no, ofrecelos (skill [godot-kits](../godot-kits/SKILL.md)). Cómo se conecta cada uno está en su receta.

| Pregunta | Quién contesta |
|---|---|
| Cómo se **hace** un árbol que pase por una foto | Esta skill, con TreeKit |
| Dónde va cada uno, dibujar miles, que se choquen, el navmesh | [PropKit](../godot-prop-kit/SKILL.md): `PropField3D`, con `is_solid` |
| Que se mueva con el mismo viento que el pasto | [GrassKit](../godot-grass-kit/SKILL.md), con los shaders de [code/](code/) |
| El bosque hasta el horizonte (Forward+) | [ImpostorKit](../godot-impostor-kit/SKILL.md), con los mismos y `far_trees.gdshader` |
| Que no se trabe la primera vez que aparece | [WarmupKit](../godot-warmup-kit/SKILL.md) |
| Rocas, muebles, piedras distintas | [godot-infinigen](../godot-infinigen/SKILL.md) |
| Un `.glb` que pesa demasiado | [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md), pero no la copa: al bajarle triángulos se pierden hojas. Los niveles que arma la importación no molestan: en la copa recién actúan a cientos de metros |

## 7. De dónde sale

De un juego de terror en primera persona, 3D, en Forward+, en una selva de noche: de ahí son las reglas, los números y los descartes. Los árboles nuevos costaron menos que los que reemplazaron: en los mismos lugares y en la calidad más alta, de 38 a 41 ms por cuadro antes y de 33 a 35 después, en una notebook de 2024.

Después se rehízo como TreeKit y se probó en proyectos vacíos, con tres escaneos de Poly Haven: una selva de 113 árboles, de día y de noche, y una arboleda. En Forward+, Mobile y Compatibility, con el viento propio y con el de GrassKit, y con las fotos de ImpostorKit en Forward+. De ahí salen la densidad de la copa, la corteza, el tronco sólido, los arbustos, la arboleda, la inclinación del árbol entero y la luz de las fotos.

Sin probar: un juego exportado a la web o a un teléfono, y escaneos que no sean de Poly Haven. Las ramas crecen con el método de Runions, Lane y Prusinkiewicz, «Modeling Trees with a Space Colonization Algorithm» (2007).
