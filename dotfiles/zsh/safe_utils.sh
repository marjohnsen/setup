# Recoverable rm, cp and mv for interactive shells (zsh or bash, GNU coreutils).
#
# Removed and overwritten files are moved to
#   $SAFE_WASTE_DIR/<UTC time>.<rm|cp|mv>.<id>/
# and are deleted permanently after SAFE_WASTE_RETENTION_DAYS.
# Operands inside the waste directory are deleted permanently.

SAFE_WASTE_DIR="${SAFE_WASTE_DIR:-${HOME:?HOME is not set}/.waste}"
SAFE_WASTE_RETENTION_DAYS="${SAFE_WASTE_RETENTION_DAYS:-30}"
SAFE_WASTE_AUTO_CLEANUP="${SAFE_WASTE_AUTO_CLEANUP:-1}" # 1 = clean up when sourced

# Print the absolute path of the GNU coreutils version of utility $1.
_safe_gnu() {
  local name bin
  for name in "g$1" "$1" "/opt/homebrew/bin/g$1" "/usr/local/bin/g$1" "/opt/local/bin/g$1"; do
    if [[ $name == /* ]]; then
      bin=$name
    elif [ -n "${ZSH_VERSION-}" ]; then
      bin=$(whence -p "$name")
    else
      bin=$(type -P "$name")
    fi
    [[ $bin == /* && -x $bin ]] || continue
    if [[ $(LC_ALL=C command "$bin" --version 2>/dev/null) == *'(GNU coreutils)'* ]]; then
      printf '%s\n' "$bin"
      return 0
    fi
  done
  printf 'safe_utils: GNU %s not found. On macOS: brew install coreutils.\n' "$1" >&2
  return 127
}

# Create the waste directory if necessary and print its physical path.
_safe_waste_dir() {
  local waste="${SAFE_WASTE_DIR%/}" home
  if [[ $waste != /* || -L $waste ]]; then
    printf 'safe_utils: waste directory must be an absolute path and not a symlink: %s\n' "$waste" >&2
    return 1
  fi
  (umask 077 && command mkdir -p -- "$waste") || return
  waste=$(CDPATH='' cd -P -- "$waste" >/dev/null && pwd -P) || return
  home=$(CDPATH='' cd -P -- "$HOME" >/dev/null && pwd -P) || return
  # The ls pattern rejects a directory that group or others can write to.
  if [[ $waste == / || "$home/" == "$waste"/* || ! -O $waste || ! -w $waste ||
    $(command ls -ld -- "$waste") != d????-??-* ]]; then
    printf 'safe_utils: unsafe waste directory (owner, mode or location): %s\n' "$waste" >&2
    return 1
  fi
  printf '%s\n' "$waste"
}

# Create and print a unique waste subdirectory for one operation ($1 = rm|cp|mv).
_safe_opdir() {
  local waste
  waste=$(_safe_waste_dir) || return
  command mktemp -d "$waste/$(command date -u +%Y%m%d-%H%M%SZ).$1.XXXXXX"
}

waste_cleanup() {
  local days="$SAFE_WASTE_RETENTION_DAYS" waste remover entry
  if [[ -z $days || $days == *[!0-9]* || $days == 0* || ${#days} -gt 6 ]]; then
    printf 'safe_utils: invalid SAFE_WASTE_RETENTION_DAYS (expected 1-999999): %s\n' "$days" >&2
    return 1
  fi
  waste=$(_safe_waste_dir) && remover=$(_safe_gnu rm) || return
  command find "$waste" -mindepth 1 -maxdepth 1 -type d \
    -name '[0-9]*Z.[cmr][pvm].*' -mmin "+$((days * 1440))" |
    while IFS= read -r entry; do
      # A read-only directory blocks the removal of its contents.
      command find "$entry" -type d ! -perm -700 -exec chmod u+rwx {} \;
      command "$remover" -rf --one-file-system --preserve-root=all -- "$entry"
    done
}

# -i and -I ask one time per operand, not one time per file in a directory.
saferm() (
  if [ -n "${ZSH_VERSION-}" ]; then emulate -L zsh; fi
  local arg rest item leaf dir lastdir='' physdir phys answer
  local remover mover opdir waste rc=0
  local recursive='' empty_dirs='' force='' verbose='' ask=never endopts=''
  local -a flags=() files=() moved=()

  for arg; do
    if [[ -n $endopts || $arg != -?* ]]; then
      files+=("$arg")
      if [ -n "${POSIXLY_CORRECT+x}" ]; then endopts=1; fi
      continue
    fi
    if [ "$arg" = -- ]; then
      endopts=1; continue
    fi
    flags+=("$arg")
    case $arg in
    --help | --version)
      command "$(_safe_gnu rm)" "$arg"; return
      ;;
    --one-file-system | --preserve-root | --preserve-root=all) continue ;;
    --interactive=never)
      ask=never; continue
      ;;
    --interactive | --interactive=always) arg=-i ;;
    --interactive=once) arg=-I ;;
    --recursive) arg=-r ;;
    --force) arg=-f ;;
    --dir) arg=-d ;;
    --verbose) arg=-v ;;
    --*)
      printf 'rm: unsupported option: %s\n' "$arg" >&2; return 1
      ;;
    esac
    rest=${arg#-}
    while [ -n "$rest" ]; do
      case ${rest:0:1} in
      r | R) recursive=1 ;;
      d) empty_dirs=1 ;;
      v) verbose=1 ;;
      f) force=1 ask=never ;;
      i) force='' ask=always ;;
      I) force='' ask=once ;;
      *)
        printf 'rm: unsupported option: -%s\n' "${rest:0:1}" >&2; return 1
        ;;
      esac
      rest=${rest:1}
    done
  done

  if [ "${#files[@]}" -eq 0 ]; then
    [ -n "$force" ] && return 0
    printf 'rm: missing operand\n' >&2
    return 1
  fi
  if [[ $ask == once && (${#files[@]} -gt 3 || -n $recursive) ]]; then
    printf 'rm: remove %d argument(s)%s? ' "${#files[@]}" "${recursive:+ recursively}" >&2
    read -r answer
    [[ $answer == [yY]* ]] || return 0
  fi

  remover=$(_safe_gnu rm) && mover=$(_safe_gnu mv) && opdir=$(_safe_opdir rm) || return
  waste=${opdir%/*}

  for item in "${files[@]}"; do
    # Without the trailing slash, a symlink to a directory is moved as a symlink.
    while [[ $item == ?*/ ]]; do item=${item%/}; done
    leaf=${item##*/}
    if [[ -z $leaf || $leaf == . || $leaf == .. ]]; then
      printf "rm: refusing to remove '%s'\n" "$item" >&2
      rc=1
      continue
    fi
    if [[ ! -e $item && ! -L $item ]]; then
      if [ -z "$force" ]; then
        printf "rm: cannot remove '%s': No such file or directory\n" "$item" >&2
        rc=1
      fi
      continue
    fi

    dir=.
    if [[ $item == */* ]]; then dir=${item%/*}; fi
    if [[ $dir != "$lastdir" ]]; then
      physdir=$(CDPATH='' cd -P -- "${dir:-/}" >/dev/null 2>&1 && pwd -P) || physdir=''
      lastdir=$dir
    fi
    if [ -z "$physdir" ]; then
      printf "rm: cannot remove '%s': directory is not accessible\n" "$item" >&2
      rc=1
      continue
    fi
    phys=${physdir%/}/$leaf
    if [[ "$waste/" == "$phys"/* ]]; then
      printf "rm: refusing to remove the waste directory or its ancestor: '%s'\n" "$item" >&2
      rc=1
      continue
    fi
    if [[ $phys == "$waste"/* ]]; then
      command "$remover" "${flags[@]}" -- "$item" || rc=1
      continue
    fi

    if [[ -d $item && ! -L $item && -z $recursive ]]; then
      if [ -z "$empty_dirs" ]; then
        printf "rm: cannot remove '%s': Is a directory\n" "$item" >&2
        rc=1
        continue
      elif [ -n "$(command ls -A -- "$item" 2>&1)" ]; then
        printf "rm: cannot remove '%s': Directory not empty\n" "$item" >&2
        rc=1
        continue
      fi
    fi
    if [ "$ask" = always ]; then
      printf "rm: remove '%s'? " "$item" >&2
      read -r answer
      [[ $answer == [yY]* ]] || continue
    fi
    moved+=("$item")
  done

  if [ "${#moved[@]}" -gt 0 ]; then
    command "$mover" --backup=numbered ${verbose:+-v} -t "$opdir" -- "${moved[@]}" || rc=1
  fi
  command rmdir -- "$opdir" 2>/dev/null
  return "$rc"
)

# cp and mv keep their semantics. GNU --backup renames each file that would be
# overwritten; those backups are then moved to the waste directory.
_safe_overwrite() (
  if [ -n "${ZSH_VERSION-}" ]; then emulate -L zsh; fi
  local op="$1"
  shift
  local arg rest opt item cmd mover opdir suffix dest rc=0
  local target='' explicit='' notarget='' noclobber='' noupdate='' endopts=''
  local -a args=("$@") operands=() dests=() roots=()

  while [ "$#" -gt 0 ]; do
    arg=$1
    shift
    if [[ -n $endopts || $arg != -?* ]]; then
      operands+=("$arg")
      if [ -n "${POSIXLY_CORRECT+x}" ]; then endopts=1; fi
      continue
    fi
    case $arg in
    --) endopts=1 ;;
    --target-directory=*) explicit=1 target=${arg#*=} ;;
    --target-directory)
      explicit=1 target=${1-}
      if [ "$#" -gt 0 ]; then shift; fi
      ;;
    --no-target-directory) notarget=1 ;;
    --no-clobber) noclobber=1 ;;
    --interactive) noclobber='' ;;
    --force) if [ "$op" = mv ]; then noclobber=''; fi ;;
    --update=none | --update=none-fail) noupdate=1 ;;
    --update | --update=all | --update=older) noupdate='' ;;
    --sparse | --no-preserve) if [ "$#" -gt 0 ]; then shift; fi ;;
    --help | --version | --archive | --recursive | --verbose | --debug | \
      --no-dereference | --dereference | --link | --symbolic-link | \
      --preserve | --preserve=* | --no-preserve=* | --sparse=* | \
      --reflink | --reflink=* | --context | --context=* | --one-file-system | \
      --strip-trailing-slashes | --remove-destination | --copy-contents | --no-copy) ;;
    --*)
      printf '%s: unsupported option: %s\n' "$op" "$arg" >&2
      return 1
      ;;
    *)
      rest=${arg#-}
      while [ -n "$rest" ]; do
        opt=${rest:0:1} rest=${rest:1}
        case $opt in
        n) noclobber=1 ;;
        i) noclobber='' ;;
        f) if [ "$op" = mv ]; then noclobber=''; fi ;;
        u) noupdate='' ;;
        T) notarget=1 ;;
        t)
          explicit=1
          if [ -n "$rest" ]; then
            target=$rest
          else
            target=${1-}
            if [ "$#" -gt 0 ]; then shift; fi
          fi
          break
          ;;
        [adHlLPpRrsvxZ]) ;;
        *)
          printf '%s: unsupported option: -%s\n' "$op" "$opt" >&2
          return 1
          ;;
        esac
      done
      ;;
    esac
  done

  cmd=$(_safe_gnu "$op") || return
  # Nothing is overwritten, and GNU does not accept --backup with these options.
  if [[ -n $noclobber || -n $noupdate ]]; then
    command "$cmd" "${args[@]}"
    return
  fi

  if [[ -z $explicit && ${#operands[@]} -gt 0 ]]; then
    target=${operands[@]: -1}
    operands=("${operands[@]:0:${#operands[@]}-1}")
  fi
  while [[ $target == ?*/ ]]; do target=${target%/}; done
  # A leading "./" prevents that find reads a path as an option.
  if [[ -n $target && $target != /* ]]; then target=./$target; fi
  if [[ -n $notarget || ! -d $target ]]; then
    dests=("$target")
  else
    for item in "${operands[@]}"; do
      while [[ $item == ?*/ ]]; do item=${item%/}; done
      dests+=("$target/${item##*/}")
    done
  fi

  mover=$(_safe_gnu mv) && opdir=$(_safe_opdir "$op") || return
  suffix=.${opdir##*/}
  command "$cmd" --backup=simple --suffix="$suffix" "${args[@]}" || rc=$?

  for dest in "${dests[@]}"; do
    if [[ -e $dest$suffix || -L $dest$suffix ]]; then roots+=("$dest$suffix"); fi
    # Only a recursive cp merges into a directory and leaves backups below it.
    if [[ $op == cp && -d $dest && ! -L $dest ]]; then roots+=("$dest"); fi
  done
  if [ "${#roots[@]}" -gt 0 ]; then
    # The suffix is only necessary in place; the waste copy gets the original name.
    # shellcheck disable=SC2016
    command find "${roots[@]}" -name "*$suffix" -prune -exec sh -c '
      mover=$1 opdir=$2 suffix=$3 rc=0
      shift 3
      for file; do
        name=${file##*/}
        "$mover" --backup=numbered -T -- "$file" "$opdir/${name%"$suffix"}" || rc=1
      done
      exit "$rc"' sh "$mover" "$opdir" "$suffix" {} + || {
        printf '%s: could not move all backups ending in %s to %s\n' "$op" "$suffix" "$opdir" >&2
        rc=1
      }
  fi
  command rmdir -- "$opdir" 2>/dev/null
  return "$rc"
)

safecp() { _safe_overwrite cp "$@"; }
safemv() { _safe_overwrite mv "$@"; }

alias cp='safecp'
alias mv='safemv'
alias rm='saferm'

if [ "$SAFE_WASTE_AUTO_CLEANUP" = 1 ]; then
  waste_cleanup || printf '%s\n' 'safe_utils: waste cleanup did not complete.' >&2
fi
