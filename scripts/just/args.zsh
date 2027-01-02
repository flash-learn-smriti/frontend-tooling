# Shared KEY=value / positional argument parsing for the just recipes (source it).
#   args_parse <usage> <positional keys> <named-only keys> [args...]
# Keys are UPPERCASE words; a trailing ! marks one required. Each key lands in the
# lowercase shell variable of the same name (a pre-set variable is the default).
# Positionals fill the positional keys not given as KEY=, in order. An unknown KEY=,
# a surplus positional or a missing required key prints <usage> and exits 2.
args_parse() {
  setopt local_options extended_glob
  local usage=$1 pos=$2 named=$3 a key k
  local -a posk=() allk=() reqk=() free=() slots=()
  local -A given=()
  shift 3
  for k in ${=pos}; do posk+=(${k%!}); allk+=(${k%!}); [[ $k == *! ]] && reqk+=(${k%!}); done
  for k in ${=named}; do allk+=(${k%!}); [[ $k == *! ]] && reqk+=(${k%!}); done
  for k in $allk; do [[ -n ${(P)${:-${(L)k}}+x} ]] || typeset -g "${(L)k}="; done
  for a in "$@"; do
    if [[ $a == [A-Z][A-Z0-9_]#=* ]]; then
      key=${a%%=*}
      (( ${allk[(Ie)$key]} )) || { print -u2 -r -- "$usage"; exit 2; }
      typeset -g "${(L)key}=${a#*=}"; given[$key]=1
    else
      free+=("$a")
    fi
  done
  for k in $posk; do [[ -n ${given[$k]-} ]] || slots+=($k); done
  (( $#free <= $#slots )) || { print -u2 -r -- "$usage"; exit 2; }
  for (( i = 1; i <= $#free; i++ )); do typeset -g "${(L)slots[i]}=${free[i]}"; done
  for k in $reqk; do [[ -n ${(P)${:-${(L)k}}} ]] || { print -u2 -r -- "$usage"; exit 2; }; done
}
