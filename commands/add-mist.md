---
description: "Agrega niebla baja al ras del suelo que los cuerpos abren al caminar; 3D y web (MistKit)."
---

Agregá **bruma baja que reacciona** al **proyecto Godot del juego** con el addon MistKit:
- un `MistField3D` donde está la bruma (o uno que sigue a la cámara o al jugador sobre un mundo grande), con su suelo en los colliders del nivel;
- un `MistStirrer3D` a los pies de los cuerpos que caminan a través de ella, y en las hojas de espada o los vehículos que la cortan;
- los ataques, hechizos y explosiones del juego reproduciendo efectos (`play()`), y su viento escrito en el campo;
- dónde está la bruma, pintado como una máscara, en bancos si la persona los quiere.

Después la persona juega y camina a través de ella; el agente arma y explica.

**No** es la niebla de distancia o de altura de la escena, las nubes de un cielo, el humo ni el fuego. **No** decide qué hace la bruma en el juego (esconder, frenar).

Cargar: `godot-mist-kit`, `godot-composition-first`.

Si falta `addons/mist_kit/`:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT mist_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá **MistKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Dónde está la bruma: un lugar (un pantano, un cementerio, un campo) o todo un mundo grande; dónde no tiene que estar (caminos, adentro, el agua).
2. Cómo se ve: una alfombra fina o una gruesa, en todos lados o en bancos que se desplazan; si tiene que tapar a alguien por partes (bruma alta, solo Forward+); una referencia (un video, un juego) ayuda.
3. Qué la agita: quién camina a través de ella, hojas de espada, vehículos; qué ataques, hechizos o explosiones la empujan, y cómo (la despejan, la soplan lejos, la arremolinan, la levantan).
4. El viento del juego, si tiene, y su niebla y su luz (un `Environment`, un ciclo de día).
5. El destino más lento (la web, un teléfono).

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin MistKit
[~] levels/swamp/swamp.tscn                        # MistField3D (follow = Player), el suelo en la capa 1
[+] levels/swamp/swamp_mist_field_3d_mask.res      # MistMap pintado con el pincel (MistKit ▸ New mask)
[~] characters/player/player.tscn                  # MistStirrer3D a los pies; uno en la hoja (effect = sweep.tres)
[+] effects/mist/stomp.tres                        # MistPush propio del juego, ajustado con Try
[~] characters/player/player.gd                    # %MistField3D.play(STOMP, at) cuando pisotea
[~] world/wind.gd                                  # escribe el viento del campo en cada frame
```

Arrancá desde `addons/mist_kit/examples/minimal/minimal.tscn` o `examples/roaming/roaming.tscn`.

## 3. Implementar

Seguí `godot-mist-kit` y `addons/mist_kit/README.md`.

- El campo: `size` para un lugar, o `follow` para un mundo grande con la niebla de la escena más allá de la ventana; `height` y `density` según el alcance; `coverage`, `bank_size` y `evolve` para los bancos. El suelo en `ground_mask`; los cuerpos que se mueven, no.
- Bruma alta, si la piden y el juego usa Forward+: un `MistBanks3D` como hijo del campo, `volumetric_fog_enabled` en el Environment, y una luz detrás de lo que tiene que recortarse.
- La máscara: seleccioná el campo, **MistKit ▸ New mask over the window** (o sobre los colliders del suelo; con la escena guardada antes), pintá con **Mask** (Ctrl borra).
- Un `MistStirrer3D` a los pies de cada cuerpo que camina; en una hoja de espada o un vehículo, con `sweep.tres` o un `MistPush` del juego.
- Los ataques y hechizos del juego: `play(effect, at, velocity)`; los efectos como `.tres`, ajustados con **Try** en el campo.
- El viento: el juego escribe `wind` desde el suyo.
- Decile a la persona cómo revisarlo: la bruma se mueve en la vista 3D; **Try** y **Play** en el inspector; después jugar: caminar, atacar, cruzar el mundo corriendo.

## 4. Listo cuando

- El campo no muestra avisos; los postes y las rocas asoman de la bruma.
- Jugando, caminar la abre y se vuelve a llenar, los efectos la empujan donde pasan, no hay bruma donde la máscara es negra, y la ventana sigue sin que la bruma se deslice.
- El build web o el teléfono, si el juego tiene uno, se ve bien con las perillas de costo ajustadas.
- Nada de reglas del juego dentro de `addons/mist_kit`.

## Antipatrones

- Un campo enorme con una `resolution` alta en vez de `follow`.
- Los cuerpos que caminan en `ground_mask`.
- Efectos como números en el código del juego en vez de recursos `MistPush`.
- La bruma leída para reglas del juego.
