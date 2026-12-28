---
name: godot-hyperframes
description: >-
  Arma el tráiler o el video de un juego Godot 4: graba las tomas con Movie
  Maker, cuadro por cuadro y sin saltos, y las monta con títulos, cortes y
  música en HyperFrames (HTML a MP4). Usar cuando el usuario quiere un tráiler,
  un teaser, un video para la tienda o las redes, grabar el juego, o nombra
  HyperFrames. No es para cinemáticas dentro del juego. Preguntá antes de
  instalar.
---

# Godot — tráiler (Movie Maker y HyperFrames)

Dos pasos. Godot **graba** las tomas; [HyperFrames](https://github.com/heygen-com/hyperframes) (Apache-2.0) las **monta** desde HTML y saca un MP4. Una cinemática que corre adentro del juego va con `AnimationPlayer`: [godot-animation](../godot-animation/SKILL.md).

## Antes

1. Preguntá para qué es (tienda, redes, festival), cuánto dura, el formato (16:9 o vertical) y si hay música **con licencia**.
2. Escribí la lista de tomas y pedí el OK: qué se ve, cuántos segundos, qué texto. El juego tiene que aparecer en los primeros segundos.
3. HyperFrames pide Node 22.19 o más nuevo y FFmpeg. Sin OK para instalarlo, entregá las tomas grabadas y que se monten en otro editor.

## 1. Grabar las tomas

Una escena por toma (`res://trailer/shot_1.tscn`): la cámara, la acción y nada de HUD de depuración. Movie Maker graba cuadro por cuadro: el video sale fluido aunque la escena corra lenta.

```bash
mkdir -p trailer_out
godot --path . --write-movie trailer_out/shot_1.ogv --fixed-fps 60 --resolution 1920x1080 --quit-after 300 res://trailer/shot_1.tscn
```

- **La carpeta de salida tiene que existir.** Si no, Godot 4.8 se cierra con un error en vez de avisar.
- La ruta es relativa al proyecto. Agregá `trailer_out/` al `.gitignore`, y un `.gdignore` vacío adentro para que Godot no la importe.
- `--quit-after` cuenta cuadros: 300 a 60 por segundo son 5 segundos. O que la escena llame a `get_tree().quit()`.
- `.ogv` es el formato recomendado. `.avi` pesa mucho más. Los dos llevan el sonido.
- La ventana no puede ser más grande que la pantalla. Para 4K en una pantalla chica, seguí la [guía de Godot](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html).
- Aprovechá: la calidad gráfica al máximo no cuesta fluidez, solo tiempo.
- Para grabar a alguien **jugando**, usá OBS: Movie Maker no va en tiempo real.
- En una Mac, `godot` es `/Applications/Godot.app/Contents/MacOS/Godot`.

Pasá cada toma a MP4 para montarla:

```bash
ffmpeg -i trailer_out/shot_1.ogv -c:v libx264 -crf 16 -pix_fmt yuv420p -c:a aac trailer_out/shot_1.mp4
```

## 2. Montar con HyperFrames (solo con OK)

En una carpeta propia, **fuera** del proyecto de Godot:

```bash
npx hyperframes init trailer
```

```bash
npx hyperframes preview
```

```bash
npx hyperframes render
```

Los dos últimos, adentro de esa carpeta. Trae sus propias skills para el agente:

- Claude Code: `claude plugin marketplace add heygen-com/hyperframes` y `claude plugin install hyperframes@hyperframes`.
- Cursor: `npx skills add heygen-com/hyperframes`, y elegí **Core Skills**.

Con eso, pedile a `/hyperframes` el montaje con la lista de tomas aprobada. Los títulos usan la fuente y los colores de `VISUAL.md`. Mostrá la vista previa antes del render final.

`hyperframes cloud render` sube el video a un servicio: preguntá antes. El render local no lo necesita.

## Anti-patrones

- Empezar con el logo del estudio.
- Mostrar algo que el juego no hace.
- Grabar con el contador de FPS o los colliders a la vista.
- Música bajada de cualquier lado: la plataforma baja el video.
- Meter el proyecto de HyperFrames, con su `node_modules`, dentro del juego.

La grabación y el paso a MP4 se probaron con Godot 4.8. Lo de HyperFrames sale de su documentación.
