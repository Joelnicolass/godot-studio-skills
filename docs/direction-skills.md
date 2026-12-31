# Skills de dirección: qué son y cómo escribir otra

Una skill de **kit** (`godot-*-kit`) explica un addon. Una de **dirección** (`godot-*-direction`) guarda **criterio**: cómo se dirige algo para que se sienta, qué números usar para empezar y qué ya se probó y no anduvo. Sale de un juego de verdad, no de una idea.

La lista de las que hay está en un solo lugar: [godot-kits](../skills/godot-kits/SKILL.md), §7.

## ¿Hace falta una nueva?

| Lo que aprendiste | Adónde va |
|---|---|
| Otro número para algo que ya está | Al rango de esa receta |
| Otro momento del mismo tema | Una receta más en `recipes.md` de la que ya existe |
| Una receta que ya tiene números, descartes y código propios | Se separa en una skill; la de antes la nombra y se queda con lo general |
| Algo que no anduvo | Una fila en su `discarded.md` |
| Código que ya usan dos juegos, o que creció | A un kit; la receta lo nombra |
| Cómo se siente **otra cosa**, y ninguna skill lo contesta | Una skill nueva |

Para una nueva tiene que haber las tres cosas: **una pregunta** que ninguna otra contesta («¿cómo se siente este momento entero?»), **un caso aprobado** en un juego, y **cinco descartes** con su motivo. Con menos es una receta, o todavía es pronto.

## Sacarla de un juego

1. **Juntá lo que dijo quien dirige**: qué aprobó, con sus valores, y qué rechazó, con su motivo. Está en los no-goals de `VISUAL.md`, en `docs/tuning.md` y en las notas de la sesión. Lo rechazado vale más que lo aprobado.
2. **Separá lo que sirve en cualquier juego.** A cada línea preguntale si valdría en un juego 2D alegre. Si no, es del ejemplo: decí para qué clase de juego vale, o sacala.
3. **Escribila** con la plantilla de abajo.
4. **Probala con quien no vio el juego**: un agente nuevo, con un pedido corriente para un juego muy distinto. Lo que tuvo que adivinar es lo que falta.
5. **Decí qué no se probó**, en «De dónde sale».

**El repo es público.** El nombre de un juego que no salió, sus fotos y las palabras de alguien van solo con el OK de su dueño, preguntado antes del primer push. Con ese OK, van en `examples/<juego>.md`, aparte: el resto de la skill se tiene que entender sin él.

## La carpeta

```
skills/godot-<tema>-direction/
├── SKILL.md          # la dirección: idea, reglas, método, síntomas
├── recipes.md        # cada pieza: para qué, números, «Se arruina»
├── discarded.md      # lo que se probó y no anduvo, y qué fue en su lugar
├── code/             # opcional: para copiar al juego, en inglés
└── examples/         # opcional: un archivo por juego, con el OK de su dueño
```

- El nombre, en inglés y terminado en `-direction`. Los archivos se llaman igual en todas.
- `SKILL.md`, corta: se lee entera cada vez. Lo largo va a `recipes.md`.
- El código, igual en `main` y en `release/spanish`; el texto, traducido.
- El código no repite un kit: lo usa, o lo nombra.

## Plantilla de SKILL.md

Estas siete secciones, en este orden:

```markdown
---
name: godot-<tema>-direction
description: >-
  <En las primeras 60 letras, qué se logra y con qué palabras lo pide la gente: hay listas que
  muestran solo eso.> <Qué trae.> Usar <al diseñar…; cuando pidan…; si algo parece…>. <Qué no es,
  y qué skill lo hace.>
---

# Godot — dirigir <tema>

<La idea en dos líneas.>

| Archivo | Cuándo |

## 1. La idea              La estructura que ordena todo (acá, los tres actos), con números, y por qué funciona
## 2. Reglas               De siete a diez. Cada una se puede romper a la vista: nada de «que quede lindo»
## 3. El método            La ficha que se muestra antes de construir; qué mirar; en qué orden se arma y cómo se prueba
## 4. Según lo que te digan    Lo que dice la gente | qué suele ser | qué probar
## 5. Listo cuando         Lo que se puede comprobar sin discutir gustos
## 6. Con las otras skills Pregunta | quién contesta. La de esta, primero
## 7. De dónde sale        Qué clase de juego, qué se probó ahí, qué agregó el kit, qué no se probó
```

Una receta: para qué, una tabla o una lista con números de arranque, y una línea **Se arruina**.

## Que no se pisen

- Cada skill contesta **una** pregunta, la primera fila de su §6. Si dos contestan la misma, son una.
- Las vecinas que nombra en su §6 la nombran a ella. Una frontera escrita de un solo lado no la ve quien entra por el otro.
- Un número tiene un dueño. Si otra lo necesita, enlaza la receta.

## Registrarla

En las dos ramas:

1. `skills/godot-kits/SKILL.md`, §7: su fila.
2. Las skills vecinas y el command por el que la gente entra (`/add-juicy`, `/implement-feature`).
3. `install.sh` (la lista de skills y el resumen del final), `uninstall.sh` y el árbol del `README.md`.
4. `python3 tools/check_kits.py`: que se encuentre, que tenga sus archivos, y que las vecinas la nombren.
5. `python3 tools/check_skill_code.py --draw`, si trae código: que cargue en un proyecto vacío. Lo que se pueda comprobar de él va a `tools/skill_code/check.gd`.
