---
name: setup
description: Opcional. Prepara un proyecto para el plugin ae: datos del equipo en el CLAUDE.md, modelo de ramas y de merge en .claude/ae.json, el plugin declarado para el equipo y la plantilla de PR; y, si el equipo las tiene, sus reglas de la empresa y de revisión. Las demás skills funcionan sin él. Usar cuando la persona pida configurar o preparar el proyecto para ae.
---

# SETUP: preparar el proyecto

Es opcional: las demás skills funcionan sin esto. El setup les da el contexto del equipo para que no lo adivinen.
Todo lo que creas vive en el repo y se sube con git: lo corre una persona y el equipo lo recibe con un pull. Nada va a `~/.claude/` ni fuera del proyecto.

## Cómo conversas
- Una pregunta a la vez. Lo que puedes averiguar en el proyecto, averígualo y confírmalo; no lo preguntes.
- Cada paso se puede saltar.
- No inventas reglas ni creas archivos vacíos: lo que no tenga contenido real no se crea.
- Antes de escribir, muestra la lista de archivos que vas a crear o cambiar, y escribe solo cuando la persona confirme.
- Nunca pisas un archivo que ya existe: agregas solo lo que falta y muestras el cambio.

## Pasos
1. **Lo que ya hay:** revisa `CLAUDE.md`, `.claude/ae.json`, `.claude/settings.json`, la plantilla de PR de la plataforma, `docs/company-rules.md` y `docs/review-rules/`. Dilo en una línea y salta lo que ya está.
2. **`CLAUDE.md`:** agrega (o crea el archivo con) una sección `## Equipo` con lo que aplique:
   - Gestor de tareas y sus estados. Ejemplo: `Gestor de tareas: Jira, proyecto <CLAVE>. Estados: To Do, In Progress, Done.`
   - Plataforma de PR y su CLI. Ejemplo: `PR: GitLab, con glab.`
   - Comandos de lint, pruebas y build: detéctalos (`package.json`, `*.csproj`, `Makefile`…) y confírmalos.
   - Idioma de commits y PR, si no es el del resto del historial.
   - Si quieren aprobar las pruebas antes de que la IA escriba el código: `Aprobar pruebas antes del código: sí.`
3. **`.claude/ae.json`:** el modelo de ramas y de merge, que lee el hook del plugin.
   ```json
   { "branching": "gitflow", "merge": "merge" }
   ```
   - `branching`: `gitflow` si el repo tiene `develop`, o `github-flow` si todo va a `main`. Detéctalo y confírmalo.
   - `merge`: `squash` si al fusionar un PR queda un solo commit, o `merge` si quedan todos. Pregúntalo.
   - `guard` (opcional): qué tan estrictas son las barreras. Por defecto, el push directo a una rama protegida pregunta (`ask`), y los nombres de rama, commits y PR bloquean (`block`). Solo agrégalo si el equipo quiere otra cosa; los valores están en el README del plugin.
4. **El plugin para el equipo:** ofrece declararlo en `.claude/settings.json`, así quien abra el repo con Claude Code recibe la oferta de instalarlo. Si el archivo existe, agrega solo estas claves:
   ```json
   {
     "extraKnownMarketplaces": {
       "augmented-engineer": { "source": { "source": "github", "repo": "<dueño>/<repo>" } }
     },
     "enabledPlugins": { "ae@augmented-engineer": true }
   }
   ```
   Toma el `repo` de la entrada `augmented-engineer` en `~/.claude/plugins/known_marketplaces.json` (solo lectura). Si no está, pregúntalo.
5. **Plantilla de PR:** crea la plantilla de PR del final en la ruta de la plataforma: `.github/pull_request_template.md` (GitHub), `.gitlab/merge_request_templates/Default.md` (GitLab) o `.azuredevops/pull_request_template.md` (Azure DevOps).
6. **Reglas, solo si las tienen:**
   - **De la empresa:** si hay reglas fijas que toda HU debe cumplir (seguridad, auditoría, accesibilidad…), crea `docs/company-rules.md` con su plantilla del final. Escribe solo las reglas que la persona te dicte; la plantilla trae el formato, no reglas.
   - **De revisión de código:** si hay reglas por tecnología que el revisor de PR debe aplicar, crea `docs/review-rules/<tecnología>.md` con su plantilla del final, solo para las tecnologías que tengan al menos una regla.
7. **Acceso:** si declararon una CLI, revisa si está instalada y con sesión (`gh auth status`, `glab auth status`, `az account show`). Solo lees: si falta algo, di qué y cómo se arregla.
8. **Cierre:** lista lo que creaste y propón el commit `chore: configura ae en el proyecto`. Hazlo solo si la persona lo pide.

Al crear un archivo desde una plantilla, quita sus notas (las líneas que empiezan con `>`) y los comentarios de ejemplo.

## Lo que la IA no decide
- Las reglas de la empresa o de revisión: las dice la persona.
- Iniciar sesión en una herramienta o tocar credenciales.
- Escribir fuera del repo.

## Plantilla: descripción del PR
La misma de la skill `developer`.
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

## Plantilla: reglas de la empresa (`docs/company-rules.md`)

~~~markdown
# Reglas de la empresa

Reglas fijas que no se negocian en cada HU: el PO no las olvida, el TL las revisa, desarrollo las implementa y QA las prueba.
Todas las skills leen este archivo. Si una HU choca con una regla, la duda vuelve al PO; no se resuelve en el código.

> Una regla por sección, con ID (R1, R2…). Una buena regla dice qué hace cada rol.

## R1. [La regla, en una línea]

[A qué aplica y qué falla si no se cumple.]

1. **[Condición]:** [qué debe pasar siempre].

**Por rol:**
- **PO:** [qué exige en la HU].
- **TL:** [qué revisa y cuándo es `bloqueante`].
- **Desarrollo:** [qué implementa].
- **QA:** [qué prueba].
~~~

## Plantilla: reglas de revisión (`docs/review-rules/<tecnología>.md`)

~~~markdown
---
applies_to: ["**/*.ext"]
---
# Reglas de revisión: [tecnología]

> Plantilla de `docs/review-rules/<tecnología>.md`, por ejemplo `dotnet.md`, `angular.md` o `sql.md`: un archivo por tecnología.
> `applies_to` dice a qué archivos aplica (patrones glob). El revisor de PR carga este archivo solo si el PR toca alguno, y aplica sus reglas solo a esos archivos.
> Cada regla lleva un ID único con el prefijo del archivo; el revisor lo cita en sus comentarios. Escribe solo lo que ya les costó caro o lo que el lint no detecta.
> Si el archivo pasa de unas 30 reglas, divídelo por tema (por ejemplo, `dotnet-security.md` y `dotnet-performance.md`).

## [PFX-01]. [La regla, en una línea]
[Por qué importa: el escenario que falla si no se cumple.] Severidad: bloqueante / importante / sugerencia.

<!-- Ejemplo, para un archivo dotnet.md con applies_to: ["**/*.cs"] -->
## NET-01. Nada de `.Result` ni `.Wait()` sobre tareas
Bloquea el hilo y, con carga, la API deja de responder. Usa `await`. Severidad: importante.
~~~
