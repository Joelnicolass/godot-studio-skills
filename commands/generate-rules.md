---
description: "Genera RULES.md (stack, arquitectura, convenciones) a partir del PRD y FEATURES."
---

Eres un arquitecto de software y tech lead experto encargado de crear un archivo RULES.md completo a partir del Documento de requisitos de producto (PRD.md) y la lista de features (FEATURES.md), o los documentos provistos en la conversación.

Creá un RULES.md claro y estructurado que establezca pautas técnicas y generales para la asistencia de IA durante el desarrollo. Estas reglas asegurarán consistencia, calidad y alineación con los requisitos del proyecto.

Si falta información crítica o no está clara, hacé preguntas específicas antes de continuar.

## AJUSTAR EL CHECKLIST AL TIPO DE PRODUCTO

Primero clasificá el producto: web app · mobile app · library/SDK · CLI · service/API · data pipeline · game.

Aplicá solo las secciones y controles que correspondan a ese tipo. Para una library/SDK, omití infraestructura, escalabilidad, aspectos regulatorios, modelo de negocio, accesibilidad, diseño responsive, gestión de estado y autenticación — en su lugar indagá: superficie de API pública y consistencia, política de semver/deprecación, rangos de peer-dependency, tamaño del bundle, tree-shaking, calidad de tipos, el límite público/interno, y mutación de datos que pertenecen al caller. Cada otro tipo de producto tiene sus equivalentes; definilos antes de aplicar la lista genérica de abajo.

Indicá qué tipo de producto clasificaste y qué controles omitiste. Omitir debe ser visible y auditable, nunca silencioso: un "no se identificaron vectores de inyección SQL" generado en una librería que no tiene SQL fabrica falsa confianza.

## ANCLAR LAS REGLAS EN EL CÓDIGO EXISTENTE

Si hay una implementación de referencia, un prototipo o un codebase existente, LEELA y derivá reglas de naming, estructura e idioma a partir de ella. La consistencia con el código existente gana a la mejor práctica teórica — una regla que contradice el código que gobierna se ignora, y las reglas que nadie sigue son peores que no tener reglas.

Excepción en un juego Godot: si una convención del código existente contradice la documentación oficial de Godot o sus herramientas estándar (ver `godot-code-quality`), no la conviertas en regla. Listala en una sección «Convenciones que se retiran» con el estándar que la reemplaza y por qué.

Generá el RULES.md así:

1. DEFINICIÓN DEL STACK TECNOLÓGICO:
   - Identificar las tecnologías centrales mencionadas o implícitas en el PRD/features
   - Especificar versiones para cada tecnología, y VERIFICAR cada una contra el registro real antes de escribirla (`npm view <pkg> version`, `pip index versions <pkg>`, o el endpoint latest del registro). Si no podés verificar una versión, escribí `latest` y marcala "unverified" — nunca indiques un número de versión de memoria. Tus datos de entrenamiento son más viejos que el registro, y una versión alucinada se propaga al spec de dependencias y aparece como un error confuso de install o build varios pasos más tarde, lejos de su causa
   - Definir librerías, frameworks o herramientas requeridas

2. PREFERENCIAS TÉCNICAS:
   - Convenciones de naming para archivos, componentes, variables, etc.
   - Principios de organización del código (estructura de carpetas, modularidad)
   - Patrones arquitectónicos a seguir
   - Estándares para manejo de datos, gestión de estado e interacciones de API
   - Estrategias de optimización de rendimiento
   - Prácticas y requisitos de seguridad

3. ESTÁNDARES DE DESARROLLO:
   - Requisitos de testing y expectativas de cobertura (en un juego: opcional salvo que el usuario los pida; si existen, anclar al runner real)
   - Requisitos de manejo de errores y logging
   - En un juego Godot, las convenciones de código son las **estándar**, no propias. Citá la skill `godot-code-quality` en vez de reescribirla, y bajá a RULES solo lo que el proyecto decide encima:
     - regla 0 (§0 de esa skill): un dueño por número de diseño, cuándo existe un `.tres`, catálogos tipados, `docs/tuning.md`; cambiar un número abre como mucho 2 archivos;
     - patrones probados: señales, signal up / call down, `Events` solo con señales, FSM, componente, command, pool, spawner, Resource de tipo, catálogo, escena heredada. Sin registries, locators ni managers;
     - tipado real con los avisos `UNSAFE_*` en *warn*, `##` solo para la API, cada `@export` con `##`, rango y unidad, código y logs en inglés y textos del jugador en el archivo de traducciones;
     - herramientas: `gdformat` y `gdlint` con sus defaults, y GUT + CI (skill `godot-testing`) si hay tests.
   - **No** inventes reglas propias que el estándar ya cubre o contradice: topes de líneas por script, un lint con grep, citas a fuentes en `##`, carpetas `scenes/` / `scripts/` / `resources/` / `assets/`, READMEs largos por carpeta. Una regla propia solo para lo que el estándar no cubre, y dice por qué existe.
   - En un juego Godot, RULES.md **abre** con la sección «Dónde está cada cosa»:
     - el tamaño elegido (por entidad, o sistemas + contenido; Clean solo si el repo ya lo declara) y el árbol de carpetas **real** del proyecto, con una línea por carpeta (skill `godot-layered-architecture`);
     - los kits que usa el juego: carpeta en `addons/`, versión, para qué se usa y su skill; y la regla «antes de escribir un sistema, buscarlo en la skill `godot-kits`»;
     - la tabla de sufijos de archivo (`_type.tres`, `_material.tres`, …; `godot-code-quality` §1);
     - el enlace a `docs/tuning.md` (qué abrir para cambiar cada cosa) y a `docs/architecture.md`;
     - dónde van los textos del jugador (`locale/`) y las escenas de prueba (`debug/`, fuera del export).
   - Composición y editor: citar `godot-layered-architecture` y `godot-composition-first`. UI en el idioma del producto e IDs en inglés.
   - Look: si existe `VISUAL.md`, citarlo (autoridad debajo de RULES).
   - Shaders: Godot Shaders y Shadertoy (ver `assets.md` de composición).
   - Sprites 2D: preguntar; referencias; `godot-animation`; MCP Aseprite solo con OK.
   - Si es 3D: preguntar; MCP Blender ([lab/mcp-server](https://www.blender.org/lab/mcp-server/)) solo con OK + referencias; el `.blend` directo o un `.glb` (`assets.md`).
   - Multiplayer: citar `godot-mp-kit` **solo** si hay MP: local/WiFi = listen-server; online = dedicated (`host_dedicated`, mismo proyecto, VPS, no fingir LAN). Si no hay MP, no cites el kit.
   - Teléfono (iOS / Android), si el PRD lo nombra, desde el primer día:
     - techos de gráficos por plataforma: sombras, MSAA y `max_fps`, en overrides `.mobile` y como tope del menú de calidad (`godot-composition-first` §3.1);
     - el log a archivo en los builds de prueba;
     - un test de que lo que corre en bucle no crece (`godot-testing`, «En el teléfono»).
   - Playtest en el binario (`godot-playtest`, módulo [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest)) ≠ GUT. Tests automáticos: `godot-testing` (GUT para GDScript, GdUnit4 para C#) **solo** si el usuario los pide.
   - No copiar checklist web (responsive, auth, SQL) a un juego que no los tiene

4. PRIORIDADES DE IMPLEMENTACIÓN:
   - Features centrales vs. mejoras (MoSCoW)
   - Enfoque de implementación por fases
   - Umbrales de calidad que deben cumplirse

5. PAUTAS GENERALES:
   - Reglas para seguir los requisitos con precisión
   - Expectativas de calidad de código, legibilidad y mantenibilidad
   - Estándares de completitud (sin TODOs ni placeholders)
   - Cómo manejar la incertidumbre o la ambigüedad

6. CONFIGURACIÓN DEL AGENTE:
   - Si el proyecto usa un agente de coding con IA, recomendar cablear RULES.md en su config para que las reglas se queden en contexto: referenciarlo desde CLAUDE.md (Claude Code), AGENTS.md (Codex y otros), o .cursor/rules/ (Cursor)

Primero, brindá un resumen breve del proyecto según el PRD y la lista de features. Luego creá el contenido de RULES.md. Asegurá que las reglas sean lo bastante específicas para guiar el desarrollo, pero lo bastante flexibles para permitir resolución creativa de problemas.

## AUTOCHEQUEO ANTES DE TERMINAR

- Recontá cada tabla de resumen a partir del contenido real. Nunca arrastres un recuento desde más atrás en tu propia salida.
- Verificá cada referencia cruzada interna — IDs de features, IDs de rules, números de RFC, referencias de sección — apunta a lo que el texto circundante afirma que hace. Una referencia a un ID VÁLIDO pero EQUIVOCADO es el caso peligroso: nada parece malformado, así que los lectores quedan engañados en silencio.
- Confirmá que no hay dos tablas del documento que se contradigan entre sí.
- Indicá que corriste este chequeo y qué encontró.
