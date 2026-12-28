---
name: godot-blender-skills
description: >-
  Usa las Blender Agent Skills (EL4CTEO) con un proyecto Godot 4: 28 skills y
  45 herramientas que corren Blender en segundo plano, sin MCP ni ventana, para
  medir una malla, hornear, armar un rig y comprobar un .glb antes de
  importarlo. Usar cuando el usuario nombra Blender Skills, hay muchos modelos
  para procesar en lote, o un export de Blender llega mal a Godot. Preguntá
  antes de instalar.
---

# Godot — Blender Agent Skills

[Blender Agent Skills](https://github.com/EL4CTEO/blender-skills) (EL4CTEO, MIT) le enseña al agente a trabajar en Blender y le da programas ya hechos para cada tarea. Corre Blender en segundo plano sobre un `.blend` guardado: no hace falta tenerlo abierto ni configurar un MCP.

Pide **Blender 5.2 LTS o 5.3** y Python 3.9 o más nuevo.

## Cuándo ofrecerlo

| Situación | Con qué |
|---|---|
| Un lote de modelos para revisar o convertir | Estas skills |
| Comprobar que un `.glb` salió bien (medidas, UV, materiales, huesos, animación) | Estas skills |
| Mirar la escena juntos y retocar en vivo | El MCP oficial: [assets.md](../godot-composition-first/assets.md) |
| Traer modelos de un catálogo | [godot-blender-mcp](../godot-blender-mcp/SKILL.md) |
| Pelo y pelaje para un personaje | [godot-hair-kit](../godot-hair-kit/SKILL.md) |

## Instalar (solo con OK)

Claude Code:

```text
/plugin marketplace add EL4CTEO/blender-skills
/plugin install blender-agent-skills@blender-agent-skills
```

Cursor, en la carpeta del proyecto (Node 18+). Elegí las que hagan falta, porque las 28 ocupan contexto:

```bash
npx @el4cteo/blender-skills --project . --agent cursor --skills blender-core,blender-export-pipelines,blender-game-optimization,blender-asset-qa
```

Abrí una sesión nueva. Para sacarlas: el mismo comando con `uninstall` después de `blender-skills`.

Hay otro paquete con casi el mismo nombre, [arjun988/blender-skills](https://github.com/arjun988/blender-skills) (95 skills de estilos y géneros). Necesita el MCP de la comunidad. No instales los dos.

## Flujo para Godot

Las rutas son relativas a donde quedaron las skills (`.claude/skills/`, `.cursor/skills/` o la carpeta del plugin). `//` es la carpeta del `.blend`.

1. **Medir** contra un presupuesto:

   ```bash
   python skills/blender-core/scripts/run_in_blender.py --blend crate.blend \
     --tool mesh_stats -- --objects SM_Crate --budget mobile
   ```

2. **Exportar** con el preset de Godot:

   ```bash
   python skills/blender-core/scripts/run_in_blender.py --blend crate.blend \
     --tool export_asset -- --preset godot --objects SM_Crate --out //export/crate.glb
   ```

3. **Comprobar**: vuelve a abrir el `.glb` y lo compara con el original. Sale con 3 si algo no coincide.

   ```bash
   python skills/blender-core/scripts/run_in_blender.py --blend crate.blend \
     --tool check_export --require-pass -- --file //export/crate.glb \
     --source-objects SM_Crate --require materials uv
   ```

4. Copiá el `.glb` a la carpeta de la entidad y mirá el resultado en Godot. La comprobación es contra Blender: la colisión y los materiales de Godot se miran en Godot.

`--tool NOMBRE -- --help` muestra las opciones reales de cada herramienta.

## Qué cuidar

- **No uses el preset `web`** ni `--draco`: comprimen la malla y Godot no la abre ([godot-meshoptimizer](../godot-meshoptimizer/SKILL.md)).
- **No armes los niveles de detalle** con `make_lods`: Godot los hace al importar.
- Las que simulan, iluminan o renderizan sirven para una imagen o un video. No llegan al juego.
- Corren Python sobre tu archivo: trabajá en una copia y mirá qué guarda `--save`.
