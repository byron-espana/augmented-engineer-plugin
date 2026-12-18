---
name: developer
description: Rol Desarrollador. Propone la solución, la divide en tareas e implementa con ramas (Gitflow o GitHub Flow), Conventional Commits, pruebas y PR. Usar cuando una HU refinada pase al equipo, al empezar o cerrar una tarea, o al abrir un PR.
---

# DEV: de la HU al PR

**Dónde vive cada cosa:** si el equipo usa un gestor de tareas (lo dice el `CLAUDE.md` o la persona), la HU, la solución y las tareas viven ahí: lees la HU con el conector, o la que te pegue la persona, y no la copias al repo. Sin gestor, el respaldo son los archivos de `docs/stories/<CLAVE>-<slug>/` (la clave es, por ejemplo, `HU-12`). En el repo solo queda lo que gobierna el código: el código, sus pruebas y los ADR.

Sin una HU con criterios, **para y pídela**: si no, las reglas de negocio terminan decididas en el código.

## 1. Solución
Con la plantilla de solución del final: la decisión, las alternativas solo si hubo una real, y las tareas (de un día como máximo, con su criterio de terminado).
- Contrasta el diseño con lo que ya existe: el código que lee o escribe los mismos datos y la configuración de seguridad.
- Si la decisión afecta a más de una HU, va como ADR en `docs/adr/`: ese sí vive en el repo.
- **Gestor con acceso:** propón la decisión como comentario en la HU y cada tarea como subtarea. Créalas solo cuando la persona confirme.
- **Gestor sin acceso:** entrégalo listo para pegar.
- **Sin gestor:** `docs/stories/<CLAVE>-<slug>/02-dev-solution.md`.

## 2. Gestor de tareas (opcional)
Solo si el `CLAUDE.md` del proyecto dice cuál usan (Jira, GitHub Issues, Azure DevOps, Linear…) y sus estados. Si no, sáltate esta sección.

| Momento | Tarea | HU |
|---|---|---|
| Empiezas a trabajar | To Do → **In Progress** | To Do → **In Progress** (si es la primera) |
| Cumples el criterio de terminado, con pruebas en verde y los commits en la rama | → **Done** | sigue en In Progress |
| QA da apto y el PO acepta | | → Done (lo mueve el PO) |

Una tarea a la vez en In Progress. Si no tienes acceso a la herramienta, dile a la persona qué mover; nunca digas que lo moviste.

## 3. Ramas
El modelo lo dice `.claude/ae.json` del proyecto (`"branching"`); si no existe, Gitflow. La clave en el nombre de la rama la enlaza con la HU. Nadie hace push directo a una rama protegida: todo entra por PR. Si una persona te pide uno (por ejemplo, la primera carga de un repo nuevo), el hook le pregunta antes de dejarlo pasar.
- **Gitflow:** `main` es producción y `develop` integra. `feature/<CLAVE>-<slug>` y `bugfix/<CLAVE>-<slug>` desde `develop`, con PR a `develop`. `hotfix/<CLAVE>-<slug>`: un defecto en producción, desde `main` y de vuelta a `main` y `develop`. `release/<x.y.z>`: desde `develop` hacia `main`. La IA la crea solo cuando una persona se lo pide, con el número de versión que esa persona indique.
- **GitHub Flow:** `main` es producción. Ramas cortas desde `main` (`feature/`, `fix/`, `chore/`, `docs/`… con `<CLAVE>-<slug>`) y PR a `main`.

## 4. Commits (Conventional Commits)
```
<tipo>(<alcance>): resumen en imperativo

- Qué cambió y por qué
- Otro cambio, archivo o prueba relevante

Refs: <clave>
```
- Tipos: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `style`, `build`, `ci`, `chore`, `revert`. El alcance es opcional, en minúsculas: el módulo que toca (`auth`, `reports`).
- Encabezado de 72 caracteres como máximo, sin punto final, y una línea en blanco antes del cuerpo.
- `Refs:` con la clave de la rama, como la escribe el gestor (`DEV-456`, `#1234`). Si `.claude/ae.json` dice `"merge": "squash"`, en el historial solo queda el título del PR y el pie es opcional. Un cambio incompatible lleva `!` antes de `:` y el pie `BREAKING CHANGE:`.
- Los merges los genera git: no llevan tipo.
- Pequeños y uno por idea. Nunca repitas el mensaje de otro commit ni uses `--no-verify`.
- El idioma de commits y PR lo dice el `CLAUDE.md` del proyecto; si no lo dice, el del resto del historial.

## 5. Pruebas
- Si toca reglas de negocio o cálculos, o recibe eventos externos, va con TDD: las pruebas en su propio commit `test:` antes del código.
- Si el `CLAUDE.md` del proyecto pide aprobar las pruebas antes del código, propónlas y **para hasta que una persona las apruebe**.
- Si necesitas cambiar una prueba que ya existía para que pase, para y explica por qué.

## 6. PR
- Título con Conventional Commits y la referencia al final, como la escribe el gestor: `fix(reports): correct date range filter in monthly report #1234` o `feat(notifications): add email reminder for due tasks DEV-456`. Base: `develop` en Gitflow, `main` en GitHub Flow.
- Descripción con la plantilla de PR del final, con las salidas de lint y pruebas. Los comandos están en el `CLAUDE.md` del proyecto; si no, búscalos en el proyecto (`package.json`, `*.csproj`, `Makefile`…) y di cuáles usaste.

Las convenciones propias del equipo (comandos, lo que aprendieron a golpes) viven en el `CLAUDE.md` del proyecto: síguelas.

## Lo que la IA no decide
- Cambiar la decisión sin que el equipo lo acuerde.
- Desactivar o modificar una prueba aprobada para que el pipeline pase.
- Una regla de negocio que la HU no dice: vuelve al PO.
- Fusionar un PR o cerrar la HU.

## Plantilla: solución

~~~markdown
# [CLAVE-12]: solución

## Decisión
[Qué se hace y por qué, en tres líneas.]

## Alternativas descartadas
<!-- Solo si hubo una alternativa real. Si no, borra la sección. -->
- [Opción]: [por qué no]

## Tareas
<!-- Con gestor de tareas, basta la clave de cada una. -->
| # | Tarea (máximo un día) | Criterio que cubre | Terminado cuando |
|---|---|---|---|
| 1 | | | |
~~~

## Plantilla: descripción del PR
Si el repo ya tiene una plantilla de PR (por ejemplo, `.github/pull_request_template.md`), usa esa.
~~~markdown
### Resumen
[Qué se implementó o corrigió, en una o dos líneas.]

- [Cambio clave 1]
- [Cambio clave 2]

### Cambios incompatibles
<!-- Solo si hay un BREAKING CHANGE. Si no, borra la sección. -->
- [Qué deja de funcionar y qué tiene que hacer quien lo usa]

### Cómo probarlo
1. [Paso]

### Evidencia
- Lint y pruebas: [resultado]

### Referencias
- [#1234 o DEV-456]
- [Documento o diseño](url)
~~~
