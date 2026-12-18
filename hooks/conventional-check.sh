#!/usr/bin/env bash
# Valida Conventional Commits en commits y títulos de PR. Lo usa git-guard.sh.
#
# Uso:
#   conventional-check.sh message [rama] < mensaje
#   conventional-check.sh pr-title "<título>" [rama]
#
# Formato del commit:
#   <tipo>(<alcance>): resumen en imperativo
#
#   - Qué cambió y por qué
#
#   Refs: <clave>
#
# Formato del título del PR:
#   <tipo>(<alcance>): resumen en imperativo <referencia>     (#1234 o DEV-456)
#
# La clave sale de la rama: feature/HU-12-slug -> HU-12; feature/1234-slug -> 1234.
# Si la rama tiene clave, la referencia del título es obligatoria, y también el pie
# Refs de cada commit salvo que AE_REQUIRE_REFS=0 (squash merge).
# Edita TYPES y los máximos para tu equipo.

TYPES='feat|fix|refactor|perf|test|docs|style|build|ci|chore|revert'
MAX_HEADER=72
MAX_TITLE=100
REQUIRE_REFS=${AE_REQUIRE_REFS:-1}
HEADER_RE="^($TYPES)(\([a-z0-9][a-z0-9._/-]*\))?!?: [^[:space:]]"
BRANCH_KEY_RE='^[a-z]+/([A-Z][A-Z0-9]+-[0-9]+|[0-9]+)-'
REF_RE='[[:space:]](#[0-9]+|[A-Z][A-Z0-9]+-[0-9]+)$'

errors=()
err() { errors+=("$1"); }

branch_key() { [[ $1 =~ $BRANCH_KEY_RE ]] && printf '%s' "${BASH_REMATCH[1]}"; }

# Commits que genera git: no se validan.
exempt() { [[ $1 =~ ^(Merge[[:space:]]|Revert[[:space:]]\"|fixup!|squash!|amend!) ]]; }

check_header() { # $1 encabezado, $2 máximo
  [[ $1 =~ $HEADER_RE ]] || err "Formato: '<tipo>(<alcance>): resumen'. Tipos: ${TYPES//|/, }. El alcance es opcional y va en minúsculas."
  (( ${#1} <= $2 )) || err "Tiene ${#1} caracteres; el máximo es $2."
  [[ $1 =~ \.$ ]] && err "No termina en punto."
}

check_message() { # $1 mensaje, $2 rama
  local msg header second key
  msg=$(printf '%s\n' "$1" | grep -v '^#')
  header=$(printf '%s\n' "$msg" | sed -n 1p)
  exempt "$header" && return 0
  check_header "$header" "$MAX_HEADER"
  second=$(printf '%s\n' "$msg" | sed -n 2p)
  [ -n "$second" ] && err "Deja una línea en blanco después del encabezado."
  [ "$REQUIRE_REFS" = 0 ] && return 0
  key=$(branch_key "$2")
  if [ -n "$key" ] && ! printf '%s\n' "$msg" | grep -Eq "^Refs: (.*[[:space:],#])?${key}([^0-9A-Za-z]|$)"; then
    err "Falta el pie 'Refs: $key', la clave de la rama $2."
  fi
}

check_title() { # $1 título, $2 rama
  local key ref
  check_header "$1" "$MAX_TITLE"
  key=$(branch_key "$2")
  [ -z "$key" ] && return 0
  if [[ $1 =~ $REF_RE ]]; then
    ref=${BASH_REMATCH[1]#\#}
    [ "$ref" = "$key" ] || err "La referencia del título ($ref) no es la clave de la rama ($key)."
  else
    case $key in
      *-*) ref=$key ;;
      *) ref="#$key" ;;
    esac
    err "Termina el título con la referencia del work item: '... $ref'."
  fi
}

report() { # $1 qué se validó
  [ ${#errors[@]} -eq 0 ] && return 0
  echo "$1 sin formato Conventional Commits:" >&2
  for e in "${errors[@]}"; do echo "  - $e" >&2; done
  return 1
}

current_branch() { git rev-parse --abbrev-ref HEAD 2>/dev/null; }

case $1 in
  message)
    check_message "$(cat)" "${2:-$(current_branch)}"
    report "Commit" || {
      echo "Ejemplo:  feat(auth): add token expiration validation" >&2
      exit 1
    } ;;
  pr-title)
    check_title "$2" "${3:-$(current_branch)}"
    report "Título del PR '$2'" || {
      echo "Ejemplo:  fix(reports): correct date range filter in monthly report #1234" >&2
      exit 1
    } ;;
  *)
    sed -n '2,7p' "$0" >&2
    exit 2 ;;
esac
