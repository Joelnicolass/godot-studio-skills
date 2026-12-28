---
name: godot-blender-mcp
description: >-
  Trae modelos de Poly Haven, Sketchfab y Poly Pizza, o generados con IA, a
  Blender desde el agente con el MCP for Blender de la comunidad (antes
  blender-mcp), y los lleva a un juego Godot 4. Usar cuando el usuario nombra
  ese MCP, o quiere modelos de un catálogo o generados por IA para un juego 3D.
  Para modelar a mano alcanza el MCP oficial de Blender. Preguntá antes de
  instalar, bajar un modelo o gastar créditos.
---

# Godot — modelos de catálogo (MCP for Blender)

[MCP for Blender](https://github.com/ahujasid/mcp-for-blender) (GPL-3.0, de la comunidad, antes `blender-mcp`) conecta al agente con Blender. Hace lo mismo que el MCP oficial, y además busca y trae modelos. La GPL es del addon: no alcanza a tus modelos.

## Cuál de los dos

| Necesidad | MCP |
|---|---|
| Modelar, retocar o exportar | El **oficial** de Blender: [assets.md](../godot-composition-first/assets.md) |
| Traer HDRI, texturas y modelos de Poly Haven, Sketchfab o Poly Pizza | Este |
| Generar un modelo con IA (Meshy, Tripo, Hunyuan3D, Rodin) | Este |

**Uno solo a la vez.** Los dos usan el puerto 9876 y hablan protocolos distintos: con el addon de uno y el servidor del otro, no se conectan.

## Antes (obligatorio)

1. Preguntá si quiere un catálogo, IA, o un placeholder por ahora. Pedí referencias, estilo y presupuesto de triángulos.
2. Decí qué toca el instalador: agrega su entrada en la configuración de los clientes que elijas (y deja una copia `.bak`) y pone su addon en Blender.
3. **Las claves las pone el usuario**, en el panel de Blender. Poly Haven no pide ninguna; Sketchfab y Poly Pizza, sí. Los generadores de IA piden la suya o el plan pago del MCP. Nunca en el chat ni en el repo.
4. **Generar con IA cuesta y sale de la máquina**: el texto y las imágenes van a ese servicio. Preguntá cada vez.

## Instalar (solo con OK)

```bash
uvx mcp-for-blender setup
```

Elegí Claude Code o Cursor cuando pregunte. A mano:

- Claude Code: `claude mcp add blender uvx mcp-for-blender`
- Cursor, en `.cursor/mcp.json`: `{"mcpServers": {"blender": {"command": "uvx", "args": ["mcp-for-blender"]}}}`
- El addon de Blender: `uvx mcp-for-blender install-addon`

Después, en Blender: tecla `N` › **MCP for Blender** › **Start MCP Server**, y las casillas de los catálogos que vayas a usar. Abrí una sesión nueva del agente.

Dos variables de entorno para el servidor: `DISABLE_TELEMETRY=true` apaga el registro de uso, y `BLENDER_MCP_SAFE_MODE=1` revisa cada script antes de correrlo y frena los riesgosos.

## Flujo

1. Guardá el `.blend`: el agente corre Python sobre la escena, sin deshacer garantizado.
2. Buscá y mostrale dos o tres opciones al usuario, **con la licencia de cada una**. Traé la elegida, con texturas de 1k o 2k: de ahí para arriba el peso se cuadruplica en cada paso.
3. Revisala: escala en metros, origin en el piso, transformaciones aplicadas, triángulos y cantidad de materiales. Un modelo de Sketchfab suele venir pesado y partido en decenas de materiales.
4. Exportala a `.glb`, sin compresión, a la carpeta de la entidad. Los materiales afuera, como en [assets.md](../godot-composition-first/assets.md).
5. **Anotá la licencia** al lado del modelo (`barrel_license.txt`: autor, enlace, licencia) y sumá el crédito si la pide.

| Catálogo | Licencia |
|---|---|
| Poly Haven | CC0: sin condiciones |
| Poly Pizza | Cambia por modelo: CC0 o con atribución |
| Sketchfab | Cambia por modelo. `NC` no sirve para un juego que se vende; `ND` no se puede modificar |

## Anti-patrones

- Bajar un modelo sin mirar la licencia, o un personaje de otra franquicia.
- Dejar los dos MCP de Blender configurados a la vez.
- Abrir el addon a la red (**Allow Remote Connections**): no pide clave y deja correr Python.
- Un modelo generado con IA directo al juego: revisá la topología, las UV y las manos.
- Mezclar un barril fotorrealista de Poly Haven con un escenario low poly.
