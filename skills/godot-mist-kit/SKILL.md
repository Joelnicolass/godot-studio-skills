---
name: godot-mist-kit
description: >-
  Niebla baja al ras del suelo que se abre cuando alguien camina; 3D, también en la web. Addon
  MistKit: un MistField3D simula una alfombra de bruma en la GPU; un cuerpo abre un surco que se
  vuelve a llenar y una espada, una ráfaga o un hechizo la empujan. Forma bancos que lleva el
  viento, solo donde una máscara la deja, sobre un mundo de cualquier tamaño; un MistBanks3D suma
  bruma alta que tapa a una persona por partes (solo Forward+). Usar para bruma, neblina, niebla de
  pantano o de cementerio, siluetas en la niebla, remolinos, o /add-mist. No es la niebla de
  distancia (el Environment), las nubes (SkyKit), humo, ni la niebla de guerra (GridKit).
---

# Godot — bruma baja que reacciona (MistKit)

Addon `addons/mist_kit/` en el proyecto del **juego**. Referencia: `addons/mist_kit/README.md`.

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project mist_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá el plugin **MistKit** (la ventana y el área de la máscara en la vista 3D, la barra «MistKit» y el pincel **Mask** con un campo seleccionado). Pedido acotado: `/add-mist`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md); la niebla y la luz propias del juego: el `Environment` (y, para un día y un cielo, [godot-sky-kit](../godot-sky-kit/SKILL.md) al lado).

## Reglas

- **Solo presentación.** La bruma se dibuja: no tiene colisión, y nada en las reglas del juego la lee. Cada cliente simula la suya; no se sincroniza por red, y un servidor dedicado no la dibuja ni la hace avanzar. Un juego que necesita «en la bruma» para sus reglas les pregunta a sus propias áreas, no al campo (para un shader, `sim_texture()`).
- **Un campo por zona de bruma.** Un lugar chico: un campo alrededor de él (`size`). Un mundo grande: un campo con `follow` = la cámara o el jugador; solo se simula y se dibuja su ventana, y la niebla de la escena sigue más allá.
- **El suelo son los colliders de `ground_mask`.** La bruma se apoya en el más bajo debajo de cada lugar, así los postes, las rocas y las casas que están encima asoman. Los cuerpos que caminan a través de ella están en otra capa. Un nivel que cambia llama a `read_ground()`.
- **Dónde está es una máscara.** Negra donde no hay bruma (un camino, adentro, un lago), pintada con el pincel o hecha desde una imagen (`MistMap.grey_of`). Bancos con `coverage` debajo de 1 y `evolve` arriba de 0; su forma, desde `shape_texture`.
- **Un mar de niebla que ondula es `billows`** (con `hollow`, valles entre los lomos y `steps` en 16). Si una alfombra espesa parece nieve bajo el sol o la luna, bajá `shadow_depth` y `direct_light`, no `density`.
- **Alguien que aparece entre la bruma es `MistBanks3D`, no más `height`.** Un hijo del campo que tapa por partes: solo en Forward+ y con `volumetric_fog_enabled` en el Environment (mirá el renderer antes de ofrecerlo). Usa el suelo, el viento, la máscara y los surcos del campo. La silueta se lee con luz detrás; en la sombra, la luz es `volumetric_fog_ambient_inject`. En la web o en un teléfono queda solo la alfombra: que la escena se entienda sin él.
- **Los efectos son recursos.** Un agitador a los pies de un cuerpo usa walk; el agitador de una hoja de espada, `presets/sweep.tres`; los ataques y hechizos del juego hacen `play()` de un preset o de su propio `.tres` de `MistPush`, ajustado con **Try** en el inspector. Un dueño por número: el recurso del efecto, nunca números en el código del juego.
- **El viento es del juego.** El juego escribe `wind` (metros por segundo en x y en z) desde su propio viento; ningún kit lee a otro. Un agitador quieto en él abre la bruma a su alrededor (`stir_in_wind`, prendido por defecto).
- **Sin escalar y derecho** (girarlo alrededor de Y está bien). `size` y `height` fijan la ventana y la alfombra.
- **Iluminación global.** `gi_mode` en Disabled (el default) deja la caja afuera, y la luz propia de la bruma es la luz ambiental del Environment (lo que se ve a través de ella sigue tomando la de la GI); Static hace que SDFGI tome las caras de la caja como una tapa sobre lo que queda debajo de la bruma. Con SDFGI en un lugar cerrado (una cueva, bajo los árboles), Dynamic ilumina la bruma con la luz de SDFGI sin esa tapa, salvo que la escena tenga un VoxelGI (toma la caja en cada frame).
- **Perillas de costo:** `resolution`, `steps`, `sim_hz`; los píxeles que cubre la bruma son lo que más cuesta (unos 2 ms de GPU sobre una pantalla 1080p entera en un Apple M4). Bajá `steps` para un teléfono o la web, y revisá cómo se ve ahí.

## Árbol

```
Level (Node3D)
├── WorldEnvironment                      # la niebla de la escena más allá de la ventana
├── Ground (StaticBody3D)                 # capa 1 = el ground_mask del campo
├── Player (CharacterBody3D, capa 2)
│   ├── MistStirrer3D                     # a los pies: walk
│   └── Sword/Blade/MistStirrer3D         # effect = sweep.tres
└── MistField3D                           # follow = Player, coverage 0.7, mask = level_mask.res
    └── MistBanks3D                       # opcional, solo Forward+: bruma alta
```

```gdscript
const GUST := preload("res://addons/mist_kit/presets/gust.tres")


func _on_stomp(at: Vector3) -> void:
	%MistField3D.play(GUST, at)
```

Arrancá desde `addons/mist_kit/examples/minimal/minimal.tscn` (una alfombra alrededor de un poste, un caminante) o `examples/roaming/roaming.tscn` (bancos sobre un campo grande, la ventana siguiendo al caminante, una máscara). La bruma alta: `examples/banks/banks.tscn`.

## Qué va dónde

| Kit | Juego |
|---|---|
| La simulación, el dibujo, la lectura del suelo, la ventana que sigue, los bancos, el formato y el pincel de la máscara | Dónde está la bruma (su máscara), qué tan alta y espesa, sus bancos |
| `MistStirrer3D`, `stir`, `play`, `MistPush` y los presets | Qué cuerpos la agitan, qué ataques y hechizos reproducen qué efecto, sus propios efectos (`.tres`) |
| `wind` | El viento del juego, escrito en cada frame |
| `sim_texture()` | Sus propios shaders que leen dónde está la bruma |

## Listo cuando

- El campo no muestra avisos; su ventana (en la vista 3D) se apoya en el suelo, y los postes y las rocas asoman.
- Jugando, caminar abre un surco que se vuelve a llenar, los efectos del juego empujan la bruma donde pasan, los bancos se desplazan con el viento, y no hay bruma donde la máscara es negra.
- Sobre un mundo grande, la ventana sigue sin que la bruma se deslice, y la niebla de la escena tapa su borde.
- Se ve bien en el destino más lento (el build web, un teléfono) con las perillas de costo ajustadas para él.
- `godot --headless --path mistkit_lab --import`, y después `godot --headless --path mistkit_lab --script res://addons/mist_kit/tests/mist_test_runner.gd` da `MISTKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Un campo del tamaño de todo el mundo con una `resolution` alta: usá `follow`.
- `FogVolume` propios o sprites de partículas para imitar una alfombra que reacciona: no se abren ni se vuelven a llenar, y FogVolume es solo de Forward+.
- Los cuerpos que caminan a través de la bruma en `ground_mask`: la bruma se apoya en sus cabezas.
- Efectos como números en el código del juego: un recurso `MistPush`.
- Leer la bruma para reglas del juego (sigilo, daño): eso lo deciden las áreas propias del juego.
