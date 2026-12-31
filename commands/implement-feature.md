---
description: "Implementa una feature de gameplay o el slice vertical en el juego Godot: árbol, OK, código, review, playtest."
argument-hint: "[feature]"
---

Implementá **una** feature de gameplay en el **proyecto Godot del juego**. Iterar un slice jugable gana a un PRD que define el título entero.

Esto **no** es `/new-mp-feature` (eso solo scaffoldea un actor MpKit). Esto **no** es `/implement-rfc` (eso sigue un RFC ya escrito). Si ya hay un RFC con ID, usá `/implement-rfc <id>`.

Si está cargada `godot-studio-workflow`, el **orquestador** (este chat) no implementa solo. Corte chico (un componente, sin escena que pueda hacer trampa): el plan queda en este chat, pero el árbol se muestra y se espera el OK igual. Si hay árbol o `res://debug/`: `studio-tech-lead` → el usuario aprueba el corte **una vez** → `studio-developer` → `studio-reviewer` → `studio-playtester` sobre la escena del `F<n>`. No preguntes otra vez si se juega. Pase visual: preguntá, y sin `VISUAL.md` no hay look. Tester GUT solo si el usuario o RULES lo piden.

Cuando vuelva el playtester, clasificá: criterio roto → developer, una corrección; la escena de debug ya muestra el resultado → reviewer; cache o CLI → este chat reimporta y relanza; falta la escena → `NEED_SETUP`, no un tech lead nuevo.

Cargar `godot-layered-architecture`, `godot-composition-first` y `godot-code-quality`. Motion: `godot-animation`. Feel jugoso de un evento ya existente: `/add-juicy` + `godot-juicy`. Un momento con peso (una muerte, un poder, un ataque que se tiene que leer): `godot-vfx-direction`, y su ficha va en el `F<n>`. Un golpe que alguien recibe (cuerpo a cuerpo, un parry): `godot-impact-direction`, con la misma ficha. FSM: `/add-state-machine` + `godot-fsm`. Plataformas 2D: `/add-platformer-2d` + `godot-platformer-2d`. Materiales / texturas: `/create-material` + `godot-material-maker`. Mecánica “como en X”: `/research-feature` + `godot-feature-research` antes de planificar. Si hay MP: `godot-mp-kit`. Si no hay MP: no cargues el kit. Antes de planificar, buscá en la skill `godot-kits` si un kit ya cubre algo de lo pedido, y cargá su skill.

## 1. Acotar (antes de código)

Si el pedido es vago, preguntá en un lote (`AskUserQuestion` en Claude Code / `AskQuestion` en Cursor, si está):

1. Qué hace el jugador / qué se ve. Una o dos frases.
2. Dónde vive (escena, actor, HUD). El tamaño del proyecto **ya está elegido**; no lo cambies.
3. ¿Hay red? Si sí: local/WiFi u online. Si no: cero RPCs.
4. 2D / 3D. Arte: placeholder salvo OK + referencias. Si hay superficies (piso, pared, terreno): ofrecé Material Maker.
5. ¿Es “como en X” (otro juego / app)? Ofrecé investigarlo (web, y decompilarlo si el juego se puede abrir; `/research-feature`), y usá el informe para los criterios.
6. ¿Falta decidir la mecánica, o la que hay funciona pero aburre? Cargá `godot-game-design` y proponé dos o tres; elige el usuario. El número de la ficha y su «Se prueba» van al `F<n>`.

No entrevistas un GDD completo. No corras `/create-prd` ni `/generate-rfcs` “por las dudas”.

Fuera de alcance de **esta** feature: anotalo y no lo construyas.

Si el corte cruza sesión + red + varios mundos, proponé un RFC corto y `/implement-rfc`. Si es un componente, HUD, un tipo (`_type.tres`), un estado: seguí acá. Si solo querés feel jugoso sobre algo que ya pega: `/add-juicy`. Si solo querés FSM o perdón de plataformas: `/add-state-machine` / `/add-platformer-2d`.

## 2. Artefactos (crecen, no se regeneran)

- Si existe `FEATURES.md`: agregá el próximo `F<n>` (IDs append-only; nunca renumeres). Criterios de aceptación en 3–8 viñetas.
- Si no existe: creá `FEATURES.md` **solo** con esta feature (F1). No inventes F2–F20.
- Si existe `PRD.md`: como mucho una línea en alcance / no-goals. No reescribas el GDD.
- No hace falta RFC. Si el usuario pide contrato escrito, un `RFCs/RFC-NNN-<slug>.md` mínimo (objetivo + aceptación + árbol).

Autoridad si hay conflicto: PRD.md > FEATURES.md > RULES.md > VISUAL.md > RFC > este plan. Si no hay PRD, gana FEATURES + RULES + lo que el usuario acaba de acotar.

## 3. Tubería (igual que un RFC chico)

### Fase 1 — plan, sin código

`studio-tech-lead` (o este chat si el corte es 1–3 archivos):

- Árbol con `[+]` / `[~]` / `[-]` + mapa de responsabilidades (`file-tree.md` de la skill `godot-studio-workflow`)
- Qué kit cubre qué pieza, o que ninguno aplica (skill `godot-kits`)
- Escena de prueba en `res://debug/`: estado inicial fácil, resultado todavía no ocurrido, acción de InputMap. Queda escrita en el `F<n>` (o en el RFC si hay contrato).
- Dónde vive cada número (regla 0: un dueño, el tipo o la raíz), con sus filas de `docs/tuning.md`, y qué patrón usa cada comunicación
- Motion: evaluar Tween vs `AnimationPlayer` (skill `godot-animation`); perillas y curva en el inspector o en la timeline
- Checklist de `adding-features.md` de la skill `godot-layered-architecture`

Mostrar el árbol. **Esperar OK** (¿más/menos piezas?).

### Fase 2 — implementar

`studio-developer` sigue el plan. Un nodo no pinta + spawnea + puntúa + cambia de escena.

### Fase 3 — review

`studio-reviewer`: cada criterio de FEATURES (o del RFC corto) con evidencia. Un pase.

## 4. Listo cuando

- El proyecto parsea headless (`godot --headless --path . --quit` sin `SCRIPT ERROR`). Si tiene `gdformat` / `gdlint` / GUT, en verde.
- La feature se ejerce en el editor (F5/F6, una acción).
- Cada criterio del `F<n>` tiene evidencia en el review.
- Los tiempos, el squash y la curva se ajustan en el inspector si hay animación.
- `docs/tuning.md` tiene las filas de la feature, y cada escena nueva se ve en el editor como en el juego.
- FEATURES.md tiene el `F<n>` y no se inventó el resto del producto; decisión + próximo paso quedan en memoria si está la skill.
