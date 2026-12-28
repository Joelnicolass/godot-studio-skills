---
name: godot-unirig
description: >-
  Le pone esqueleto y pesos a una malla 3D sin huesos con SkinTokens o UniRig
  (modelos de IA de código abierto) y la deja animable en Godot 4. Usar cuando
  un modelo no tiene rig, hay que riggear un animal, un monstruo o muchos
  personajes, o el usuario nombra UniRig, SkinTokens o auto-rig. Pide una placa
  NVIDIA; en una Mac, Rigify o la demo web. Preguntá antes de instalar o subir
  un modelo.
---

# Godot — esqueletos automáticos (SkinTokens, UniRig)

[UniRig](https://github.com/VAST-AI-Research/UniRig) mira una malla, arma un esqueleto y reparte los pesos. [SkinTokens](https://github.com/VAST-AI-Research/SkinTokens) es su sucesor, de los mismos autores: **empezá por ese**. Los dos son MIT.

## Con qué

| Situación | Con qué |
|---|---|
| Placa NVIDIA con 14 GB o más | SkinTokens |
| Placa NVIDIA con 8 GB | UniRig |
| Mac, o sin placa NVIDIA, y un humanoide común | **Rigify**, que viene con Blender |
| Mac, y un animal o un bicho raro | La [demo web](https://huggingface.co/spaces/VAST-AI/SkinTokens) de SkinTokens, o a mano en Blender |
| Un sombrero, una cola o una oreja que tiembla | No hace falta esqueleto: [godot-jiggle-kit](../godot-jiggle-kit/SKILL.md) |

## Antes (obligatorio)

1. Preguntá qué se va a animar: decide qué huesos importan (mandíbula, cola, dedos).
2. **La demo web sube el modelo a un tercero.** Pedí el OK, sobre todo si no es de uso libre.
3. Local: decí que baja PyTorch, CUDA y los modelos entrenados, varios GB, fuera de la carpeta del juego.
4. La malla: una sola pieza, cerrada, en pose neutra (brazos separados del cuerpo), en metros y con las transformaciones aplicadas.

## Instalar SkinTokens (solo con OK)

Python 3.11, CUDA 12.1 o más nuevo y [uv](https://docs.astral.sh/uv/). Cambiá `cu128` por la versión de CUDA de la placa:

```bash
git clone https://github.com/VAST-AI-Research/SkinTokens.git
cd SkinTokens
uv venv --python 3.11
source .venv/bin/activate
uv pip install torch==2.7.0 torchvision==0.22.0 torchaudio==2.7.0 --index-url https://download.pytorch.org/whl/cu128
uv pip install -r requirements.txt
uv pip install flash-attn --no-build-isolation
python download.py --model
```

## Flujo

1. **Generar.** `--use_transfer` conserva las texturas y la escala del original:

   ```bash
   python demo.py --input dragon.glb --output dragon_rig.glb --use_transfer
   ```

2. **Revisar en Blender** antes de animar nada. Si aparece un nodo `glTF_not_exported`, borralo. En modo pose, doblá codos, rodillas, cuello, cola y alas.
3. **Corregir el esqueleto, no los pesos.** Si falta un hueso o está corrido, arreglalo en Blender, exportá, y pedí solo los pesos:

   ```bash
   python demo.py --input dragon_fixed.glb --output dragon_rig.glb --use_skeleton --use_transfer
   ```

4. **Ponerles nombre a los huesos** (`Head`, `Tail1`…). Los que genera no dicen qué son, y el código y las animaciones los buscan por nombre.
5. **Exportar** a `.glb` sin compresión, a la carpeta de la entidad.

Para una carpeta entera, `--input` y `--output` aceptan carpetas.

## En Godot

- **Humanoide con animaciones de otro personaje:** en el import, **Advanced…** › el `Skeleton3D` › Retarget › **Bone Map**, con `SkeletonProfileHumanoid`. Los huesos se asignan a mano, y las animaciones necesitan el mismo perfil en su import.
- **Animal o monstruo:** las animaciones se hacen en Blender sobre este esqueleto. No hay perfil que las traslade.
- Cómo animar y con qué ritmo: [godot-animation](../godot-animation/SKILL.md).

## Anti-patrones

- Dar por bueno el rig con la pose de reposo: los pesos malos se ven recién al doblar.
- Animar primero y corregir el esqueleto después: se pierden las animaciones.
- Un personaje principal con cara y dedos sin revisar cada hueso.
- Subir a la demo web el modelo de un cliente.

No se probó en este kit: los comandos salen de la documentación de cada repo. Si uno falla, mirá su README antes de probar variantes.
