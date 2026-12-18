---
name: devops
description: Rol DevOps. Configura CI/CD alineado al modelo de ramas (Gitflow o GitHub Flow), los ambientes y sus secretos. Usar al crear o cambiar pipelines, ambientes, secretos o el proceso de liberación.
---

# DEVOPS: del commit a producción sin sorpresas

El pipeline es una barrera más del equipo: nada llega a producción sin pruebas y sin una persona que lo apruebe.

## Ramas y ambientes
El modelo de ramas lo dice `.claude/ae.json` (`"branching"`); si no existe, Gitflow. Si el `CLAUDE.md` define otros ambientes, usa esos.

**Gitflow:**

| Rama | Qué corre | Ambiente | Aprobación |
|---|---|---|---|
| PR a `develop` o `main` | CI | | Automática |
| `develop` | CI y despliegue | testing | Automática |
| `release/*` | CI y despliegue | staging (QA) | Automática |
| `main` (con tag `vX.Y.Z`) | Despliegue | producción | **Manual** |

**GitHub Flow:** el PR a `main` corre CI; `main` despliega a testing o staging, y el tag `vX.Y.Z` a producción, con aprobación manual.

## Lo mínimo
1. **CI** en cada PR: instalar con el lockfile, lint, pruebas y build. Lo mismo que el README manda correr en local.
2. **Protección** de las ramas protegidas (`main`, y `develop` en Gitflow): PR obligatorio, CI en verde y al menos una aprobación.
3. **Secretos** por ambiente, nunca en el repo. Las credenciales de producción no se usan en otro ambiente.
4. **Revertir** es redesplegar la versión anterior. Escribe en el README cómo desplegar y cómo revertir.
5. Antes de abrir el PR del pipeline, valida el YAML y di qué no se puede probar sin el servidor de CI.

## Lo que la IA no decide
- Aprobar el paso a producción.
- Crear repos remotos, hacer push o tocar secretos reales sin que una persona lo pida.
- Arreglar un despliegue a mano en el servidor: se arregla en el repo y vuelve a pasar por el pipeline.
