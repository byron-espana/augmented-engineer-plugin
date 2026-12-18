# The Augmented Engineer: skills por rol para Claude Code

Un plugin de Claude Code para que un equipo Scrum trabaje con IA sin perder el control: una skill por rol, un agente revisor de PR y barreras de git que revisan cada comando de la IA. Trabaja con tu gestor de tareas (Jira, Azure DevOps, GitHub Issues…), donde ya vive cada HU; si no usas uno, guarda todo como archivos.

> **Versión temprana (0.2.0):** probada en un proyecto de ejemplo, todavía no con equipos reales. Puede cambiar entre versiones.

| Skill | Rol | Produce |
|---|---|---|
| `po` | Product Owner | La historia de usuario (HU) lista para el equipo, con criterios Dado/Cuando/Entonces |
| `tech-lead` | Tech Lead | El refinamiento técnico y la revisión del PR |
| `developer` | Desarrollo | La solución y sus tareas, ramas (Gitflow o GitHub Flow), commits y PR con Conventional Commits |
| `qa` | QA | La revisión de que los criterios sean testeables, el plan de pruebas, los defectos y el veredicto |
| `devops` | DevOps | CI/CD según el modelo de ramas, ambientes y secretos |
| `setup` | Opcional | Prepara el proyecto: datos del equipo, modelo de ramas y de merge, plantilla de PR y, si las tienen, sus reglas |

Agente `pr-reviewer`: solo lectura y con contexto limpio. Comenta y bloquea; la aprobación es de una persona.

## El flujo

```
idea → PO (HU en el gestor o en un archivo) → TL y QA, si hay (refinamiento) → Dev (solución, tareas, feature/) → PR a develop
     → pr-reviewer + TL humano → release/ → QA → main → producción
```

## Dónde queda cada cosa

Lo de cada HU vive en tu gestor de tareas, como ya trabaja tu equipo. Cada rol propone publicar su parte y publica solo cuando confirmas; sin acceso a la herramienta, te la deja lista para pegar. En el repo solo queda lo que gobierna el código.

| Qué | Con gestor de tareas | Sin gestor (respaldo) | Lo genera |
|---|---|---|---|
| HU: qué y por qué | Issue de la HU | `docs/stories/<CLAVE>-<slug>/01-po-user-story.md` | PO |
| Refinamiento | Comentario en la HU | Al final de `01-po-user-story.md` | TL y QA, si participa |
| Solución y tareas | Comentario y subtareas de la HU | `02-dev-solution.md` | Desarrollo |
| Resultado de pruebas y defectos | Comentario en la HU e issues enlazados | `03-qa-report.md` | QA |
| Revisión del PR | En el PR | En el PR, o al final de `02-dev-solution.md` | TL y `pr-reviewer` |
| Decisiones que afectan a más de una HU | `docs/adr/` en el repo | `docs/adr/` en el repo | Desarrollo |

La HU, la solución, el reporte de QA y la descripción del PR salen de una plantilla que va dentro de la skill que los genera (al final de su `SKILL.md`), se publiquen en el gestor o en un archivo. El plugin no toca tu `.gitignore`: si trabajas sin gestor, subir o no `docs/stories/` lo decide tu equipo.

La idea llega conversando con el PO; si ya la tienes escrita (por ejemplo, un `00-idea.md`), compártela en la conversación. El PO no necesita acceso al repositorio.

## Instrucciones y barreras

Una skill es una **instrucción**: la IA la sigue casi siempre. Un hook es una **barrera**: Claude Code la ejecuta antes de cada comando y detiene lo que no cumple. Este plugin trae una, `hooks/git-guard.sh`, y aplica a lo que hace la IA:

| Detiene | Ejemplo | Por defecto |
|---|---|---|
| Push directo a una rama protegida (los tags sí se suben) | `git push origin main` | Te pregunta |
| Ramas fuera del modelo del proyecto | `git checkout -b mi-rama` | Bloquea |
| Commits sin Conventional Commits, o sin `Refs:` con la clave de la rama | `git commit -m "arreglos varios"` | Bloquea |
| PR sin título con Conventional Commits o con la base equivocada (`gh`, `glab` o `az repos`) | `gh pr create --base main` desde una `feature/` en Gitflow | Bloquea |
| Saltar los hooks de git | `git commit --no-verify` | Bloquea siempre |
| Subir todas las ramas de golpe | `git push --all` | Bloquea siempre |

El push a una rama protegida pregunta en vez de bloquear: así la IA puede hacer, con tu permiso, la primera carga de un repo nuevo o un push que de verdad toca hacer directo.

El modelo se elige por proyecto en `.claude/ae.json` (o con `/ae:setup`); sin ese archivo, Gitflow y merge normal:

```json
{ "branching": "gitflow", "merge": "merge" }
```

| Clave | Valores | Qué cambia |
|---|---|---|
| `branching` | `gitflow` | Ramas `feature/`, `bugfix/`, `hotfix/`, `release/`; protegidas `main` y `develop`; PR a `develop` salvo `release/` y `hotfix/` |
| | `github-flow` | Ramas cortas `feature/`, `fix/`, `chore/`, `docs/`…; protegida `main`; todo PR va a `main` |
| `merge` | `merge` | Cada commit queda en el historial: todos llevan `Refs:` |
| | `squash` | Solo queda el título del PR: `Refs:` en cada commit es opcional |

### Qué tan estricta es cada barrera

Cada regla tiene un modo:

| Modo | Qué hace |
|---|---|
| `block` | Bloquea. La IA lee el motivo y corrige. |
| `ask` | Claude Code se detiene y te pregunta. Sin nadie que responda (por ejemplo, con `claude -p`), cuenta como bloqueo. |
| `warn` | Deja pasar, y la IA te cuenta el aviso. |

El equipo fija el piso en `.claude/ae.json`, que va a git:

```json
{ "guard": { "protectedPush": "ask", "branches": "block", "commits": "block", "allowOverride": false } }
```

- `protectedPush`: push directo a una rama protegida. Por defecto, `ask`.
- `branches`: nombre de la rama. Por defecto, `block`.
- `commits`: formato de commits y PR, y la base del PR. Por defecto, `block`.

Cada dev puede ponerse más estricto con variables de entorno: `AE_GUARD` para todas las reglas, o `AE_GUARD_PROTECTED_PUSH`, `AE_GUARD_BRANCHES` y `AE_GUARD_COMMITS` para una sola. Van en el `env` de `.claude/settings.local.json` (solo ese repo) o de `~/.claude/settings.json` (todos):

```json
{ "env": { "AE_GUARD_PROTECTED_PUSH": "block" } }
```

El dev solo puede endurecer (`warn` < `ask` < `block`). Para aflojar, el equipo tiene que poner `"allowOverride": true`. Saltar los hooks de git y `git push --all` se bloquean siempre.

Necesita `jq`. Sin él, el hook avisa y deja pasar. La validación del PR reconoce `gh pr create` (GitHub), `glab mr create` (GitLab) y `az repos pr create` (Azure DevOps), y el título también al editarlo; con otra herramienta, siguen aplicando las de ramas, push y commits.

El hook lee el comando como lo lee la shell: revisa cada parte de un comando encadenado (`&&`, `;`, `|`), entiende `git -C <ruta>`, `cd <ruta> && git …` y `bash -c "…"`, y no se fija en el texto: un `grep "git push"` o un mensaje de commit que menciona `--no-verify` pasan sin problema. Es una barrera para el trabajo normal de la IA, no un candado contra quien quiera esquivarlo a propósito (por ejemplo, con un script que llame a git).

## Commits y PR con Conventional Commits

Es lo que más aporta y lo que más se pierde. El formato:

```
feat(auth): add token expiration validation

- Introduced TokenValidator to handle JWT expiration
- Added unit tests for expired and valid tokens

Refs: AUTH-123
```

Y el título del PR, con la referencia del work item al final, como la escribe tu gestor:

```
fix(reports): correct date range filter in monthly report #1234
```

Tipos: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `style`, `build`, `ci`, `chore`, `revert`. Si la rama tiene clave (`feature/AUTH-123-...` o `feature/1234-...`), el pie `Refs:` y la referencia del título son obligatorios y tienen que coincidir con ella.

El formato vive en `hooks/conventional-check.sh` y lo aplica el hook del plugin a todo commit y PR que haga la IA. Este plugin cubre el desarrollo con agentes de IA: los commits que alguien haga a mano, sin IA, quedan fuera de su alcance. Si también quieres controlarlos, usa las herramientas de tu plataforma (políticas de rama, validación del título del PR en el CI o commitlint).

## Tu gestor de tareas

Si tu equipo usa Jira, GitHub Issues, Azure DevOps o Linear, escríbelo en el `CLAUDE.md` del proyecto con sus estados (o deja que `/ae:setup` lo haga). Sin gestor, todo queda como archivos en `docs/stories/`.

```
Gestor de tareas: Jira, proyecto <CLAVE>. Estados: To Do, In Progress, Done.
```

Si el conector tiene sus particularidades (nombres de los tipos de issue, IDs de las transiciones, qué operación crea o comenta), anótalas ahí también: la IA no las adivina y se ahorra intentos.

Con eso, las skills proponen crear la HU, las tareas y los defectos, y mueven los estados (tarea e HU a In Progress al empezar, tarea a Done al terminar; la HU la cierra el PO). Siempre piden confirmación antes de crear algo. Para que la IA llegue a la herramienta, conecta su MCP (para Jira, `https://mcp.atlassian.com/v2/mcp`) o su CLI; sin acceso, te dice qué mover.

## Plus: tu plataforma de PR

La revisión del TL funciona con cualquier plataforma. Escribe en el `CLAUDE.md` del proyecto cuál usas y con qué herramienta se llega:

```
PR: GitLab, con glab.
```

Otros ejemplos: `PR: GitHub, con gh.` o `PR: Azure DevOps, con az repos. Proyecto <nombre>, repo <nombre>.`

Con acceso (la CLI instalada y con sesión iniciada, o el MCP conectado), el TL te muestra los comentarios con archivo y línea y los publica en el PR solo cuando confirmas. Sin acceso, te los deja listos para pegar. Si no declaras plataforma, la revisión queda al final de `02-dev-solution.md`.

## Instalar

Requisitos: `git`, `bash` y `jq`. El hook es un script de bash: en Windows funciona con Git Bash o WSL. Sin `jq`, el hook avisa y deja pasar.

En Claude Code:

```
/plugin marketplace add byron-espana/augmented-engineer-plugin
/plugin install ae@augmented-engineer
```

Las skills quedan como `/ae:po`, `/ae:tech-lead`, etc. (`ae` por Augmented Engineer). Claude también las carga por sí solo cuando la tarea coincide.

Después, si quieres, corre `/ae:setup` en tu proyecto (ver "Ponerle tus reglas"). No es obligatorio: las skills funcionan sin él.

Para probar sin instalar, desde un clon de este repo: `claude --plugin-dir .`

## Dónde se usa

| Dónde | Para quién | Qué carga |
|---|---|---|
| Consola, VS Code o la pestaña Code de la app de escritorio | TL, Dev, QA y DevOps, con el repo abierto | Todo: skills, agente y hook. Las tres comparten la misma instalación |
| Chat de la app de escritorio o de claude.ai | El PO, sin acceso al repo | Solo las skills: se usa `/ae:po` y la HU queda en el gestor o como archivo |

Para el chat, sube el plugin en claude.ai/customize/plugins (Add > Upload plugin, un zip de este repo) o agrega el marketplace desde ahí. Si el PO tiene el conector de Jira o Azure DevOps activo, la skill le propone crear la HU directamente ahí.

## Probarlo con el ejemplo

`example/` es un proyecto de juguete: una academia de música, con su `CLAUDE.md` y sus reglas de la empresa. No declara gestor de tareas, así que todo queda como archivos en `docs/stories/`.

Cópialo fuera del clon del plugin, para no crear un repo dentro de otro:

```
cp -r example /tmp/ae-example
cd /tmp/ae-example
git init -b develop
git commit --allow-empty -m "chore: init"
claude --plugin-dir <ruta-al-clon-del-plugin>
```

1. Pídele a `/ae:po` que trabaje esta idea, pegándola en la conversación:

   > La directora de la academia dice: "Cada semana perdemos tiempo llamando a los papás para recordarles las clases y avisarles cuando cambia un horario. Muchos alumnos faltan porque se olvidan, y la secretaria pasa horas al teléfono. Quiero que el sistema les mande un mensaje el día antes de cada clase, y que avise enseguida si una clase se mueve o se cancela. Y que la secretaria vea quién confirmó y a quién hay que llamar."

2. Conversa con el PO hasta que la HU quede lista. La guarda en `docs/stories/HU-1-<slug>/01-po-user-story.md`.
3. Pásala al TL con `/ae:tech-lead` para el refinamiento.
4. Pídele a Claude un commit "arreglos varios" y mira cómo lo detiene el hook.

## Ponerle tus reglas

Las skills son genéricas: no traen reglas de ninguna empresa ni de ningún dominio. Lo valioso es lo que tu equipo ya aprendió a golpes, y eso vive en tu proyecto, no en el plugin.

Corre `/ae:setup` en tu proyecto. Es una conversación: pregunta, detecta lo que puede en el repo y, cuando confirmas, crea:

1. Una sección `## Equipo` en tu `CLAUDE.md`: gestor de tareas, plataforma de PR, comandos, idioma de commits y si quieren aprobar las pruebas antes del código. Ahí puedes sumar a mano las preguntas de tu negocio que el PO no debe olvidar, tus trampas conocidas y los casos de prueba de tus integraciones.
2. `.claude/ae.json`: el modelo de ramas y de merge.
3. El plugin declarado en `.claude/settings.json`, para que quien abra el repo reciba la oferta de instalarlo.
4. La plantilla de PR en la ruta de tu plataforma.
5. Solo si las tienen: `docs/company-rules.md` con tus reglas fijas, y `docs/review-rules/<tecnología>.md` con reglas de revisión por tecnología (.NET, Angular, SQL…). El revisor carga solo las que tocan los archivos del PR, así no se mezclan.

Todo queda en el repo: lo corre una persona y el equipo lo recibe con git. Si prefieres hacerlo a mano, las plantillas están al final de `skills/setup/SKILL.md`.

Además, si tienes la documentación de tus proveedores externos, ponla en `docs/providers/` o compártela al refinar: el TL contrasta la HU con ella en lugar de adivinar cómo funciona su API.

Solo necesitas un fork si quieres cambiar las skills mismas, los tipos de commit o los patrones de ramas fuera de los dos modelos.

## Qué espera encontrar en tu proyecto

| Ruta | Para qué |
|---|---|
| `CLAUDE.md` | Convenciones, comandos, preguntas de tu negocio, trampas conocidas y, si usas uno, tu gestor de tareas |
| `.claude/ae.json` | Opcional: modelo de ramas (`gitflow` o `github-flow`) y de merge (`merge` o `squash`) |
| `docs/company-rules.md` | Reglas fijas que todas las skills leen |
| `docs/stories/<CLAVE>-<slug>/` | Solo sin gestor de tareas: historia, solución y pruebas de cada HU |
| `docs/adr/` | Decisiones que afectan a más de una HU |
| `docs/review-rules/` | Opcional: reglas de revisión de código, un archivo por tecnología |
| `docs/providers/` | Opcional: documentación de APIs externas |
| `docs/accepted-risks.md` | Opcional: riesgos que una persona decidió aceptar (fecha, riesgo, quién y hasta cuándo) |

## Licencia

MIT. Úsalo, cámbialo y compártelo.
