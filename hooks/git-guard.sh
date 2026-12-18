#!/usr/bin/env bash
# Barreras de git para Claude Code (hook PreToolUse sobre Bash).
# Una skill le pide algo a la IA; este hook no la deja saltárselo.
# Salida 2 = bloquea y Claude lee el motivo. Salida 0 = deja pasar.
#
# Cada proyecto elige su modelo en .claude/ae.json (si no existe, Gitflow y merge normal):
#   { "branching": "gitflow" | "github-flow", "merge": "merge" | "squash" }
# El formato de commits y títulos de PR vive en conventional-check.sh.
#
# El comando se lee como lo lee la shell: se separa en segmentos (; && || | y saltos de
# línea), respetando comillas y heredocs, y solo se revisan los segmentos que ejecutan
# git, gh, glab o az. Un grep o un echo que mencionan "git push" no se tocan.

# Para exigir la clave de la HU en la rama (feature/HU-12-slug o feature/1234-slug), quita el '?' de KEY.
KEY='(([A-Z][A-Z0-9]+-[0-9]+|[0-9]+)-)?'
CHECK="$(dirname "${BASH_SOURCE[0]}")/conventional-check.sh"
# Lectura byte a byte (rápida); el validador recibe el idioma original para contar bien los acentos.
ORIG_LC_ALL=${LC_ALL-}
export LC_ALL=C
check() { LC_ALL=$ORIG_LC_ALL bash "$CHECK" "$@"; }

command -v jq >/dev/null || { echo "git-guard: instala jq para activar las barreras de git" >&2; exit 0; }
input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
cwd=$(jq -r '.cwd // "."' <<<"$input")
[ -z "$cmd" ] && exit 0
[[ $cmd =~ (^|[^[:alnum:]_-])(git|gh|glab|az)([[:space:]]|$) ]] || exit 0

block() { echo "$1" >&2; exit 2; }

# ---------------------------------------------------------------------------
# Lectura del comando
# Deja todas las palabras en T; cada segmento empieza en SEG_START[n] y, si tiene
# un heredoc, su cuerpo está en HD[SEG_HD[n]].
# ---------------------------------------------------------------------------
s=$cmd; n=${#s}; i=0
T=(); SEG_START=(0); SEG_HD=(-1); HD=(); PENDING=()

end_segment() { SEG_START+=(${#T[@]}); SEG_HD+=(-1); }

# Copia tal cual un $( ... ) o un `...`, con sus heredocs, hasta cerrarlo.
read_subst() {
  local c depth=1 delim line
  if [ "${s:i:1}" = '`' ]; then
    WORD+='`'; i=$((i+1))
    while [ $i -lt $n ] && [ "${s:i:1}" != '`' ]; do WORD+=${s:i:1}; i=$((i+1)); done
    WORD+='`'; i=$((i+1)); return
  fi
  WORD+='$('; i=$((i+2))
  while [ $i -lt $n ] && [ $depth -gt 0 ]; do
    c=${s:i:1}
    if [ "$c" = '<' ] && [ "${s:i:2}" = '<<' ] && [ "${s:i:3}" != '<<<' ]; then
      local rest=${s:i}
      local re="^<<-?[[:space:]]*['\"]?([A-Za-z_][A-Za-z0-9_]*)['\"]?"
      if [[ $rest =~ $re ]]; then
        delim=${BASH_REMATCH[1]}
        WORD+=${BASH_REMATCH[0]}; i=$((i+${#BASH_REMATCH[0]}))
        while [ $i -lt $n ] && [ "${s:i:1}" != $'\n' ]; do WORD+=${s:i:1}; i=$((i+1)); done
        while [ $i -lt $n ]; do
          WORD+=$'\n'; i=$((i+1))
          line=${s:i}; line=${line%%$'\n'*}
          WORD+=$line; i=$((i+${#line}))
          [[ $line =~ ^[[:space:]]*$delim[[:space:]]*$ ]] && break
        done
        continue
      fi
    fi
    case $c in
      "'") WORD+=$c; i=$((i+1))
           while [ $i -lt $n ] && [ "${s:i:1}" != "'" ]; do WORD+=${s:i:1}; i=$((i+1)); done
           WORD+="'"; i=$((i+1)); continue ;;
      '(') depth=$((depth+1)) ;;
      ')') depth=$((depth-1)) ;;
    esac
    WORD+=$c; i=$((i+1))
  done
}

# Lee una palabra de la shell desde i: quita comillas y escapes como lo haría bash.
read_word() {
  local c nx
  WORD=''; QUOTED=0
  while [ $i -lt $n ]; do
    c=${s:i:1}
    case $c in
      ' '|$'\t'|$'\n'|';'|'&'|'|'|'<'|'>'|'('|')') return ;;
      '\')
        nx=${s:i+1:1}
        [ "$nx" != $'\n' ] && WORD+=$nx
        i=$((i+2)) ;;
      "'")
        QUOTED=1; i=$((i+1))
        while [ $i -lt $n ] && [ "${s:i:1}" != "'" ]; do WORD+=${s:i:1}; i=$((i+1)); done
        i=$((i+1)) ;;
      '"')
        QUOTED=1; i=$((i+1))
        while [ $i -lt $n ]; do
          c=${s:i:1}
          case $c in
            '"') i=$((i+1)); break ;;
            '\')
              nx=${s:i+1:1}
              case $nx in
                '$'|'`'|'"'|'\') WORD+=$nx ;;
                $'\n') ;;
                *) WORD+="\\$nx" ;;
              esac
              i=$((i+2)) ;;
            '$')
              if [ "${s:i+1:1}" = '(' ]; then read_subst; else WORD+=$c; i=$((i+1)); fi ;;
            '`') read_subst ;;
            *) WORD+=$c; i=$((i+1)) ;;
          esac
        done ;;
      '$')
        if [ "${s:i+1:1}" = '(' ]; then read_subst; else WORD+=$c; i=$((i+1)); fi ;;
      '`') read_subst ;;
      *) WORD+=$c; i=$((i+1)) ;;
    esac
  done
}

# Después de un salto de línea, consume los cuerpos de los heredocs pendientes.
read_heredocs() {
  local d line body
  for d in "${PENDING[@]}"; do
    body=''
    while [ $i -lt $n ]; do
      line=${s:i}; line=${line%%$'\n'*}
      i=$((i+${#line}+1))
      [[ $line =~ ^[[:space:]]*$d[[:space:]]*$ ]] && break
      body+=$line$'\n'
    done
    HD+=("$body")
  done
  PENDING=()
}

while [ $i -lt $n ]; do
  c=${s:i:1}
  case $c in
    ' '|$'\t') i=$((i+1)) ;;
    $'\n') i=$((i+1)); read_heredocs; end_segment ;;
    ';'|'('|')') i=$((i+1)); end_segment ;;
    '|') i=$((i+1)); case ${s:i:1} in '|'|'&') i=$((i+1)) ;; esac; end_segment ;;
    '&')
      if [ "${s:i+1:1}" = '>' ]; then
        i=$((i+2)); [ "${s:i:1}" = '>' ] && i=$((i+1))
        while [ "${s:i:1}" = ' ' ]; do i=$((i+1)); done; read_word
      else
        i=$((i+1)); [ "${s:i:1}" = '&' ] && i=$((i+1)); end_segment
      fi ;;
    '<'|'>')
      if [ "${s:i:3}" = '<<<' ]; then
        i=$((i+3))
      elif [ "${s:i:2}" = '<<' ]; then
        i=$((i+2)); [ "${s:i:1}" = '-' ] && i=$((i+1))
        while [ "${s:i:1}" = ' ' ]; do i=$((i+1)); done
        read_word
        PENDING+=("$WORD")
        last=$((${#SEG_HD[@]}-1))
        [ "${SEG_HD[$last]}" = -1 ] && SEG_HD[$last]=$((${#HD[@]}+${#PENDING[@]}-1))
        continue
      else
        i=$((i+1)); case ${s:i:1} in '>'|'&'|'|') i=$((i+1)) ;; esac
      fi
      while [ "${s:i:1}" = ' ' ]; do i=$((i+1)); done
      read_word ;;
    '#') while [ $i -lt $n ] && [ "${s:i:1}" != $'\n' ]; do i=$((i+1)); done ;;
    *)
      read_word
      # "2>&1": el número pegado a la redirección no es un argumento.
      if [[ $WORD =~ ^[0-9]+$ ]] && [ $QUOTED = 0 ] && [[ ${s:i:1} = [\<\>] ]]; then :; else T+=("$WORD"); fi ;;
  esac
done
read_heredocs

# ---------------------------------------------------------------------------
# Configuración del repo donde corre cada segmento
# ---------------------------------------------------------------------------
load_repo() { # $1 directorio
  current=$(git -C "$1" symbolic-ref --short -q HEAD 2>/dev/null || git -C "$1" rev-parse --abbrev-ref HEAD 2>/dev/null)
  root=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null || echo "$1")
  branching=gitflow; merge=merge
  if [ -f "$root/.claude/ae.json" ]; then
    branching=$(jq -r '.branching // "gitflow"' "$root/.claude/ae.json" 2>/dev/null || echo gitflow)
    merge=$(jq -r '.merge // "merge"' "$root/.claude/ae.json" 2>/dev/null || echo merge)
  fi
  case $branching in
    github-flow)
      BRANCH="^(feature|fix|bugfix|hotfix|chore|docs|refactor)/${KEY}[a-z0-9][a-z0-9-]*\$"
      BRANCH_HINT="feature/<CLAVE>-<slug>, fix/..., chore/... o docs/..., desde main"
      PROTECTED='main|master' ;;
    *)
      branching=gitflow
      BRANCH="^develop\$|^(feature|bugfix|hotfix)/${KEY}[a-z0-9][a-z0-9-]*\$|^release/[0-9]+\.[0-9]+\.[0-9]+\$"
      BRANCH_HINT="feature/<CLAVE>-<slug> o bugfix/... desde develop, hotfix/... desde main, o release/<x.y.z>"
      PROTECTED='main|master|develop' ;;
  esac
  if [ "$merge" = squash ]; then export AE_REQUIRE_REFS=0; else unset AE_REQUIRE_REFS; fi
}

abs_dir() { case $1 in /*) printf '%s' "$1" ;; '~'*) printf '%s' "$HOME${1#\~}" ;; *) printf '%s' "$2/$1" ;; esac; }

# ---------------------------------------------------------------------------
# 1. Ramas según el modelo del proyecto
# ---------------------------------------------------------------------------
check_branch_name() {
  [[ $1 =~ $BRANCH ]] || block "Rama '$1' fuera del modelo $branching. Usa $BRANCH_HINT."
}

git_new_branch() { # $1 subcomando, resto: argumentos
  local sub=$1 tok name='' del=0 pos=()
  shift
  while [ $# -gt 0 ]; do
    tok=$1; shift
    case $sub:$tok in
      checkout:-b|checkout:-B|checkout:--orphan|switch:-c|switch:-C|switch:--create|switch:--force-create|switch:--orphan|worktree:-b|worktree:-B)
        name=$1; shift ;;
      switch:--create=*|switch:--force-create=*|switch:--orphan=*|checkout:--orphan=*) name=${tok#*=} ;;
      branch:-d|branch:-D|branch:--delete|branch:-l|branch:--list|branch:-a|branch:--all|branch:-r|branch:--remotes|branch:--show-current|branch:-u|branch:--set-upstream-to*|branch:--unset-upstream|branch:--edit-description|branch:--contains*|branch:--no-contains*|branch:--merged*|branch:--no-merged*|branch:--points-at*|branch:-v|branch:-vv|branch:--verbose|branch:--format*|branch:--sort*|branch:-c|branch:-C|branch:--copy)
        del=1 ;;
      branch:-m|branch:-M|branch:--move) del=2 ;;
      branch:--) ;;
      branch:-*) ;;
      branch:*) pos+=("$tok") ;;
    esac
  done
  if [ "$sub" = branch ]; then
    [ $del = 1 ] && return
    [ ${#pos[@]} -eq 0 ] && return
    if [ $del = 2 ]; then name=${pos[${#pos[@]}-1]}; else name=${pos[0]}; fi
  fi
  [ -n "$name" ] && check_branch_name "$name"
}

# ---------------------------------------------------------------------------
# 2. Nada de push directo a una rama protegida: todo entra por PR. Los tags sí se suben.
# ---------------------------------------------------------------------------
git_push() {
  local tok tags=0 pos=() spec dst
  while [ $# -gt 0 ]; do
    tok=$1; shift
    case $tok in
      --all|--mirror|--branches) block "git push $tok sube también las ramas protegidas ($PROTECTED). Sube solo tu rama de trabajo." ;;
      --tags) tags=1 ;;
      --repo|-o|--push-option|--receive-pack|--exec) shift ;;
      --) pos+=("$@"); break ;;
      -*) ;;
      *) pos+=("$tok") ;;
    esac
  done
  if [ ${#pos[@]} -le 1 ]; then
    if [ $tags = 0 ] && [[ $current =~ ^($PROTECTED)$ ]]; then
      block "Push directo a una rama protegida ($current). Sube tu rama de trabajo y abre un PR."
    fi
    return
  fi
  for spec in "${pos[@]:1}"; do
    dst=${spec#+}
    dst=${dst##*:}
    [ "$dst" = HEAD ] && dst=$current
    dst=${dst#refs/heads/}
    [[ $dst =~ ^($PROTECTED)$ ]] && block "Push directo a una rama protegida ($dst). Sube tu rama de trabajo y abre un PR."
  done
}

# ---------------------------------------------------------------------------
# 3. Commits con Conventional Commits
# ---------------------------------------------------------------------------
# Si el -m trae "$(cat <<'EOF' ... EOF)", el mensaje es el cuerpo del heredoc.
expand_message() {
  local v=$1 re="<<-?[[:space:]]*['\"]?([A-Za-z_][A-Za-z0-9_]*)['\"]?"
  if [[ $v =~ $re ]]; then
    awk -v d="${BASH_REMATCH[1]}" 'f && $0 ~ "^[[:space:]]*" d "[[:space:]]*$" {exit} f {print} /<</ {f=1}' <<<"$v"
  elif [[ $v == *'$('* || $v == *'`'* ]]; then
    return 1
  else
    printf '%s\n' "$v"
  fi
}

git_commit() { # $1 cuerpo del heredoc del segmento; resto: argumentos
  local body=$1 tok ch j vals=() files=() skip=0 msg='' part file
  shift
  while [ $# -gt 0 ]; do
    tok=$1; shift
    case $tok in
      --) break ;;
      --no-verify) block "No saltes los hooks de git con --no-verify: corrige el mensaje." ;;
      --no-edit|--fixup|--fixup=*|--squash|--squash=*|-C|--reuse-message|--reuse-message=*) skip=1
        case $tok in --fixup|--squash|-C|--reuse-message) shift ;; esac ;;
      --message) vals+=("$1"); shift ;;
      --message=*) vals+=("${tok#*=}") ;;
      --file) files+=("$1"); shift ;;
      --file=*) files+=("${tok#*=}") ;;
      --author|--date|--cleanup|--trailer|--template|--reedit-message|--pathspec-from-file) shift ;;
      --*) ;;
      -?*)
        # Banderas cortas agrupadas: -am "msg", -nm "msg", -m"msg".
        j=1
        while [ $j -lt ${#tok} ]; do
          ch=${tok:j:1}
          case $ch in
            n) block "No saltes los hooks de git con -n (--no-verify): corrige el mensaje." ;;
            m|F|c|C|t)
              if [ $((j+1)) -lt ${#tok} ]; then part=${tok:j+1}; else part=$1; shift; fi
              case $ch in
                m) vals+=("$part") ;;
                F) files+=("$part") ;;
                c|C) skip=1 ;;
              esac
              break ;;
          esac
          j=$((j+1))
        done ;;
    esac
  done
  [ $skip = 1 ] && [ ${#vals[@]} -eq 0 ] && [ ${#files[@]} -eq 0 ] && return

  for part in "${vals[@]}"; do
    part=$(expand_message "$part") || block "Escribe el mensaje del commit literal (con -m o con un heredoc) para poder validarlo."
    [ -n "$msg" ] && msg+=$'\n\n'
    msg+=$part
  done
  for file in "${files[@]}"; do
    case $file in
      -|/dev/stdin) part=$body ;;
      *) file=$(abs_dir "$file" "$dir"); part=$( [ -f "$file" ] && cat "$file" ) ;;
    esac
    [ -n "$msg" ] && msg+=$'\n\n'
    msg+=$part
  done
  [ -z "$msg" ] && block "Escribe el mensaje del commit con -m o con un heredoc, para poder validarlo."
  out=$(printf '%s\n' "$msg" | check message "$current" 2>&1) || block "$out"
}

# ---------------------------------------------------------------------------
# 4. PR: título con Conventional Commits y base correcta según el modelo de ramas
# Cada CLI nombra distinto las banderas. Ojo: en az, -t es la rama destino.
# ---------------------------------------------------------------------------
pr_command() { # $1 herramienta, $2 create|edit; resto: argumentos
  local tool=$1 action=$2 tok title='' has_title=0 base='' head=$current
  local title_f base_f head_f body_f base_hint
  shift 2
  case $tool in
    gh)   title_f='--title|-t'; base_f='--base|-B'; head_f='--head|-H'; body_f='--body|-b|--body-file|-F'; base_hint='--base' ;;
    glab) title_f='--title|-t'; base_f='--target-branch|-b'; head_f='--source-branch|-s'; body_f='--description|-d'; base_hint='--target-branch' ;;
    az)   title_f='--title'; base_f='--target-branch|-t'; head_f='--source-branch|-s'; body_f='--description|-d'; base_hint='--target-branch' ;;
  esac
  while [ $# -gt 0 ]; do
    tok=$1; shift
    local flag=${tok%%=*} val=''
    if [[ $tok == --*=* ]]; then val=${tok#*=}; else val=$1; fi
    if [[ $flag =~ ^($title_f)$ ]]; then
      title=$val; has_title=1
    elif [[ $flag =~ ^($base_f)$ ]]; then
      base=$val
    elif [[ $flag =~ ^($head_f)$ ]]; then
      head=$val
    elif [[ ! $flag =~ ^($body_f)$ ]]; then
      continue
    fi
    [[ $tok == --*=* ]] || shift
  done

  if [ "$action" = edit ]; then
    [ $has_title = 1 ] || return
    out=$(check pr-title "$title" "-" 2>&1) || block "$out"
    return
  fi
  [ $has_title = 1 ] || block "Indica el título del PR. Ejemplo: --title \"feat(auth): add token validation #1234\"."
  out=$(check pr-title "$title" "$head" 2>&1) || block "$out"
  [ -n "$base" ] || block "Indica la rama destino con $base_hint."
  base=${base#refs/heads/}
  head=${head#refs/heads/}
  if [ "$branching" = github-flow ]; then
    [[ $base =~ ^(main|master)$ ]] || block "En GitHub Flow los PR van a main. La base indicada es '$base'."
  elif [[ $base =~ ^(main|master)$ ]] && [[ ! $head =~ ^(release|hotfix)/ ]]; then
    block "Solo release/ y hotfix/ abren PR hacia $base. Desde '$head' la base es develop."
  fi
}

# ---------------------------------------------------------------------------
# Revisión de cada segmento
# ---------------------------------------------------------------------------
check_segment() { # $1 cuerpo del heredoc; resto: palabras del segmento
  local body=$1 prog sub
  shift
  # Lo que va antes del programa: variables, sudo, env, time, palabras de control...
  while [ $# -gt 0 ]; do
    case $1 in
      [A-Za-z_]*=*|'{'|'}'|'!'|if|then|else|elif|do|while|until|time|command|builtin|exec|nohup|sudo|env|xargs) shift ;;
      *) break ;;
    esac
  done
  [ $# -eq 0 ] && return
  prog=${1##*/}; shift

  case $prog in
    cd)
      case ${1:-} in
        ''|-) ;;
        *) dir=$(abs_dir "$1" "$dir") ;;
      esac ;;
    bash|sh|zsh)
      # bash -c "..." : se revisa el comando de adentro con este mismo hook.
      [ "${1:-}" = -c ] && [ -n "${2:-}" ] && run_nested "$2" ;;
    eval)
      run_nested "$*" ;;
    git)
      local gdir=$dir
      while [ $# -gt 0 ]; do
        case $1 in
          -C) gdir=$(abs_dir "$2" "$gdir"); shift 2 ;;
          -c|--git-dir|--work-tree|--namespace|--exec-path) shift 2 ;;
          -*) shift ;;
          *) break ;;
        esac
      done
      [ $# -eq 0 ] && return
      sub=$1; shift
      load_repo "$gdir"
      local saved=$dir; dir=$gdir
      case $sub in
        checkout|switch|branch) git_new_branch "$sub" "$@" ;;
        worktree) [ "${1:-}" = add ] && { shift; git_new_branch worktree "$@"; } ;;
        push) git_push "$@" ;;
        commit) git_commit "$body" "$@" ;;
      esac
      dir=$saved ;;
    gh|glab|az)
      load_repo "$dir"
      case "$prog ${1:-} ${2:-} ${3:-}" in
        'gh pr create'*)          pr_command gh create "${@:3}" ;;
        'gh pr edit'*)            pr_command gh edit "${@:3}" ;;
        'glab mr create'*)        pr_command glab create "${@:3}" ;;
        'glab mr update'*)        pr_command glab edit "${@:3}" ;;
        'az repos pr create'*)    pr_command az create "${@:4}" ;;
        'az repos pr update'*)    pr_command az edit "${@:4}" ;;
      esac ;;
  esac
}

run_nested() {
  local out
  out=$(jq -n --arg c "$1" --arg d "$dir" '{tool_input:{command:$c},cwd:$d}' | bash "${BASH_SOURCE[0]}" 2>&1) && return
  block "$out"
}

dir=$cwd
total=${#SEG_START[@]}
for ((k=0; k<total; k++)); do
  start=${SEG_START[$k]}
  if [ $((k+1)) -lt $total ]; then stop=${SEG_START[$((k+1))]}; else stop=${#T[@]}; fi
  len=$((stop-start))
  [ $len -gt 0 ] || continue
  hd=''
  [ "${SEG_HD[$k]}" != -1 ] && hd=${HD[${SEG_HD[$k]}]}
  check_segment "$hd" "${T[@]:start:len}"
done

exit 0
