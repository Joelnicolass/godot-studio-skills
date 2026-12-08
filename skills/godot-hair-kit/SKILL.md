---
name: godot-hair-kit
description: >-
  Pelo y pelaje para personajes 3D en un juego Godot 4 con el addon HairKit:
  cards de pelo (tiras pintadas con muchos pelos, como dibujan el pelo los
  juegos) puestas sobre cualquier personaje por el script de Blender del kit
  con los huesos que las balancean, o hechas en Godot (HairCardMesh);
  texturas de pelos pintadas a partir de unos pocos números (lacio,
  ondulado, con rulos, crespo, en mechones, una trenza, cejas, pestañas,
  barba de días) y horneadas en el editor (HairStrands); shaders de cards
  que no necesitan ordenar, en todos los renderers y en la web (Kajiya-Kay,
  pelo físico con el color de la melanina y la luz de los lóbulos de
  Marschner, pelo toon con anillo de ángel y contorno, versiones de borde
  suave para cejas y pestañas); capas de pelaje sobre cualquier malla con
  UVs, con esqueleto o sin él (HairShells3D); mechones que se balancean con
  spring bones, se mantienen fuera de la cabeza y de los hombros y vuelan
  con un viento con ráfagas (HairLocks3D). Usar cuando el usuario quiere pelo, un
  peinado, cards de pelo, una cola de caballo, una trenza, un afro,
  flequillo, cejas, pestañas, barba de días, pelaje, un animal peludo,
  terciopelo, pelo que se mueve o vuela con el viento, pelo de anime o
  toon, pelo teñido o canoso, o /add-hair. No es el modelo de la cabeza o
  del cuerpo, la ropa, la animación, ni lo que significa el pelo para el
  juego.
---

# Godot — pelo y pelaje (HairKit)

Addon `addons/hair_kit/` en el proyecto del **juego**. Referencia: `addons/hair_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project hair_kit
```

Habilitá el plugin **HairKit** (al seleccionar un HairLocks3D vuelve a encontrar sus mechones, al seleccionar un HairShells3D vuelve a hacer sus copias; las clases y sus botones andan sin él). El script de Blender es `addons/hair_kit/blender/hair_cards.py` (Blender 4.2 o más nuevo). Pedido acotado: `/add-hair`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md); modelos con Blender: preguntá antes de usar un MCP de Blender, como dice esa skill.

## Reglas

- **Cards, no pelos sueltos.** Una cabeza de pelo son unos cientos de cards en capas, cada una pintada con muchos pelos. Ponelas con el script de Blender del kit (`--style lank,bob,bangs,ponytail,afro,braid,brows,lashes`) o traé cards de cualquier programa con las mismas UVs (u dentro de una columna del atlas, v de la raíz a la punta), tangentes a lo ancho y, si querés, colores de vértice (R un valor por card, G qué tan afuera está su capa).
- **Primero un preset, después sus números.** El pelo, las cejas y las pestañas llevan cada uno un material de `presets/materials/` en su **Material Override**; el look propio del juego es una copia guardada como `.tres` del juego, nunca números en el código. Las cejas y las pestañas llevan uno suave (`*_soft_face`, `toon_face`).
- **Colores de pelo real desde la melanina.** Con `hair_physical`, cualquier color natural es `melanin` y `redness`; un tinte, las canas y las puntas más claras son `dye`, `grey`, `tip_lighten`, no una textura nueva.
- **El borde va con el renderer.** `Dither Still` (el de por defecto) sin TAA, `Dither Moving` con TAA o FSR 2, `Cut` para toon o de lejos. Cards mezcladas (suaves) solo donde son pocas y están pegadas a la piel.
- **El brillo desde atrás necesita sombras.** Una luz de contraluz detrás del personaje, con sombras prendidas; sin ellas la luz de atrás ilumina toda la cabeza.
- **Los mechones son huesos.** El script agrega cadenas `Hair00.0`, `Hair00.1`… bajo el hueso de la cabeza; el rig de otro programa sirve con cualquier prefijo. Un `HairLocks3D` bajo el `Skeleton3D` los encuentra; esferas y cápsulas de colisión bajo él para la cabeza, el cuello y los hombros, cada una en su hueso.
- **El movimiento viene del juego por dos llamadas.** `locks.wind = Vector3(...)` desde el viento del juego, `locks.shake(strength)` en un golpe o un salto. El kit no nombra ningún otro sistema.
- **El pelaje son capas.** Un `HairShells3D` bajo la malla, un material `fur_*`; el material propio del padre es la piel entre los pelos (el color de la raíz del pelaje). Menos `shells` en cosas chicas o lejanas.
- **Texturas de pelos desde números.** Un `HairStrands` con columnas `HairStrandKind` y **Bake**: ninguna textura de pelos pintada a mano salvo que el juego ya tenga una. La misma `rng_seed`, el mismo atlas.
- **El mismo pelo en cada corrida.** El `--seed` del script, la `rng_seed` del atlas, la `rng_seed` de los mechones (o el `rng` de la partida).
- **Ningún kit depende de otro.** El juego pasa el viento y las sacudidas.

## Árbol

```
Hero (CharacterBody3D, hero.gd)                    # llama a %HairLocks3D.shake() cuando recibe un golpe
└── Model (hero.glb, Hijos editables)
    └── Rig
        └── Skeleton3D
            ├── Body
            ├── Hair                                # Material Override: hero_hair.tres (desde physical_brown)
            ├── Brows, Lashes                       # Material Override: physical_soft_face.tres
            └── HairLocks3D                         # prefix = "Hair"
                ├── Head (SpringBoneCollisionSphere3D)
                └── Shoulders (SpringBoneCollisionCapsule3D)
```

Arrancá desde `addons/hair_kit/examples/minimal/minimal.tscn` (un chibi con pelo largo, cinco looks) y `examples/gallery/gallery.tscn` (cada estilo, pelaje, cada forma de card).

## Qué va dónde

| Kit | Juego |
|---|---|
| Los atlas de pelos y su horneado, las cards (`HairCardMesh`, el script de Blender), los shaders de pelo y pelaje, el balanceo de los mechones, el viento y las sacudidas, las capas de pelaje | El modelo del personaje y su grupo `Scalp`, qué estilo y qué look, los materiales propios del juego (`.tres`), de dónde viene el viento, cuándo sacudir |
| Presets (tipos, atlas, materiales) | Sus propios looks y atlas (`.tres`) |

## Listo cuando

- El pelo, las cejas y las pestañas muestran sus materiales en el editor; ningún `HairLocks3D` ni `HairShells3D` muestra avisos; el `found` de los mechones los nombra.
- **Shake** en el inspector sacude el pelo en la vista 3D; jugando, el pelo queda atrás de la cabeza y se acomoda, se mantiene fuera de la cabeza y de los hombros, y vuela con el viento.
- El look se sostiene en el renderer del juego (y en la web si sale ahí): sin parpadeo, sin pelo que se desvanece de lejos, una línea del pelo sin escalones.
- `godot --headless --path hairkit_lab --script res://addons/hair_kit/tests/hair_test_runner.gd` da `HAIRKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Alpha Blend en una cabeza entera de cards (parpadea: las cards mezcladas se ordenan por malla).
- Un tubo por pelo, o miles de cards para un personaje de fondo.
- Una textura de pelos pintada a mano cuando la hacen unos pocos números.
- El viento o las sacudidas escritos dentro del kit, o los números del pelo en el código.
- Spring bones armados a mano, una cadena a la vez, todas iguales.
- Una luz de atrás sin sombras sobre el pelo (brilla toda la cabeza).
