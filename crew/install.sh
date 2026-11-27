#!/usr/bin/env bash
# crew installer — link the crew skill into every agent harness found in $HOME.
#
#   crew/install.sh [--harness LIST] [--uninstall] [--dry-run] [--force] [--bin]
#
# LIST: comma-separated subset of claude,agents,codex,opencode,cursor (default: all).
# Never deletes user data: a conflicting path is only replaced with --force, and
# even then only by moving it aside to <path>.bak-crew-<YYYYmmdd-HHMMSS>.

set -euo pipefail

MARKER='<!-- crew-command -->'
ALL_HARNESSES='claude,agents,codex,opencode,cursor'
DRY_RUN=0
FORCE=0
UNINSTALL=0
DO_BIN=0
HARNESS_ARG=$ALL_HARNESSES

# ------------------------------------------------------------------ output

die() { # die <message> [exit-code]
  printf 'install.sh: %s\n' "$1" >&2
  exit "${2:-1}"
}

usage() {
  cat <<EOF
usage: crew/install.sh [--harness LIST] [--uninstall] [--dry-run] [--force] [--bin]

options:
  --harness LIST  comma-separated subset of: $ALL_HARNESSES (default: all)
  --uninstall     remove only what this installer created (crew-owned symlinks
                  and command files marked "$MARKER")
  --dry-run       print every action as "would ...", change nothing
  --force         move a conflicting path aside to <path>.bak-crew-<timestamp>
  --bin           also symlink the CLI to \$HOME/.local/bin/crew
EOF
}

# act <verb> <detail...> — one line per action, "would <verb> ..." under --dry-run.
act() {
  if (( DRY_RUN )); then
    printf 'would %s\n' "$*"
  else
    printf '%s\n' "$*"
  fi
}

# ------------------------------------------------------------------ location

# Absolute physical directory of this script — works when called through a symlink.
CREW_ROOT=$(
  p=${BASH_SOURCE[0]}
  while [[ -L $p ]]; do
    d=$(dirname -- "$p")
    t=$(readlink -- "$p")
    if [[ $t == /* ]]; then p=$t; else p=$d/$t; fi
  done
  CDPATH= cd -P -- "$(dirname -- "$p")" && pwd -P
)

# ------------------------------------------------------------------ arguments

while [[ $# -gt 0 ]]; do
  case $1 in
    --harness)
      [[ $# -ge 2 ]] || die "--harness needs a list value (one or more of: $ALL_HARNESSES)" 2
      HARNESS_ARG=$2
      shift
      ;;
    --uninstall) UNINSTALL=1 ;;
    --dry-run)   DRY_RUN=1 ;;
    --force)     FORCE=1 ;;
    --bin)       DO_BIN=1 ;;
    -h|--help)   usage; exit 0 ;;
    *)           die "unknown option: $1 (try --help)" 2 ;;
  esac
  shift
done

[[ -n $HARNESS_ARG ]] || die "--harness list must not be empty" 2
case $HARNESS_ARG in
  *$'\n'*)         die "--harness list must not contain newlines" 2 ;;
  ,*|*,|*,,*)      die "--harness list must not contain empty entries" 2 ;;
esac

SELECTED=()
IFS=',' read -ra _names <<< "$HARNESS_ARG"
for _n in "${_names[@]}"; do
  case $_n in
    claude|agents|codex|opencode|cursor) SELECTED+=("$_n") ;;
    *) die "unknown harness: '$_n' (expected one or more of: $ALL_HARNESSES)" 2 ;;
  esac
done
unset _names _n

# ------------------------------------------------------------------ sanity

[[ -f $CREW_ROOT/SKILL.md ]] || die "not a crew checkout: $CREW_ROOT/SKILL.md is missing"
if (( ! UNINSTALL )); then
  for _n in "${SELECTED[@]}"; do
    case $_n in
      opencode) [[ -f $CREW_ROOT/harness/opencode-command.md ]] || die "missing $CREW_ROOT/harness/opencode-command.md" ;;
      cursor)   [[ -f $CREW_ROOT/harness/cursor-command.md ]]   || die "missing $CREW_ROOT/harness/cursor-command.md" ;;
    esac
  done
  if (( DO_BIN )); then
    [[ -f $CREW_ROOT/bin/crew ]] || die "missing $CREW_ROOT/bin/crew"
  fi
fi
unset _n

# ------------------------------------------------------------------ primitives

# points_to <symlink> <target> — true when <symlink> already resolves to <target>.
points_to() {
  local cur resolved
  cur=$(readlink -- "$1" 2>/dev/null) || return 1
  [[ $cur == "$2" ]] && return 0
  resolved=$(readlink -f -- "$1" 2>/dev/null) || return 1
  [[ $resolved == "$2" ]]
}

# do_backup <path> — move an existing path aside, never delete or clobber it.
# Picks the first free <path>.bak-crew-<ts>[-N] name (a dangling symlink there
# counts as taken), moves with `mv -T --no-clobber` (never into an existing
# directory), and returns 0 only when the move verifiably succeeded (source
# gone, backup present). Otherwise prints a skip line, touches nothing and
# returns 1 — callers then leave the destination alone. --dry-run only reports.
do_backup() {
  local src=$1 bak ts n
  ts=$(date +%Y%m%d-%H%M%S)
  bak=$src.bak-crew-$ts
  n=1
  while [[ -e $bak || -L $bak ]]; do
    n=$((n + 1))
    bak=$src.bak-crew-$ts-$n
  done
  act backup "$src -> $bak"
  if (( DRY_RUN )); then
    return 0
  fi
  if ! mv -T --no-clobber -- "$src" "$bak" 2>/dev/null; then
    act skip "$src: backup to $bak failed, left in place"
    return 1
  fi
  if [[ -e $src || -L $src ]] || [[ ! -e $bak && ! -L $bak ]]; then
    act skip "$src: backup to $bak failed, left in place"
    return 1
  fi
  return 0
}

# make_link <dest> <target> — create parent dirs and symlink <dest> -> <target>.
make_link() {
  act linked "$1"
  if (( ! DRY_RUN )); then
    mkdir -p -- "$(dirname -- "$1")"
    ln -s -- "$2" "$1"
  fi
}

# write_cmd <dest> <src> — put a command file in place atomically: the template
# is staged as a temp file in the destination's directory, then `mv -T` replaces
# the directory entry — hardlinked copies elsewhere keep their own content.
write_cmd() {
  local dest=$1 src=$2 tmp
  act wrote "$dest"
  if (( DRY_RUN )); then
    return 0
  fi
  mkdir -p -- "$(dirname -- "$dest")"
  tmp=$(mktemp -- "${dest}.tmp-crew.XXXXXX")
  if ! cp -- "$src" "$tmp"; then
    rm -f -- "$tmp"
    die "cannot stage $src into $(dirname -- "$dest")"
  fi
  chmod --reference="$src" -- "$tmp" 2>/dev/null || true
  if ! mv -T -- "$tmp" "$dest"; then
    rm -f -- "$tmp"
    die "cannot put $dest in place"
  fi
}

# ------------------------------------------------------------------ install

# install_link <dest> <target> — symlink conflict rules.
install_link() {
  local dest=$1 target=$2
  if [[ -L $dest ]]; then
    if points_to "$dest" "$target"; then
      act ok "$dest"
      return
    fi
    if (( FORCE )); then
      if do_backup "$dest"; then
        make_link "$dest" "$target"
      fi
    else
      act skip "$dest: symlink to $(readlink -- "$dest"), not crew (use --force)"
    fi
    return
  fi
  if [[ -e $dest ]]; then
    if (( FORCE )); then
      if do_backup "$dest"; then
        make_link "$dest" "$target"
      fi
    else
      act skip "$dest: exists, not a crew symlink (use --force)"
    fi
    return
  fi
  make_link "$dest" "$target"
}

# install_cmd <dest> <src> — command-file conflict rules (marker = ours).
# A symlink at <dest> is always a conflict (never ok, never read through);
# only regular files are ever read.
install_cmd() {
  local dest=$1 src=$2
  if [[ -L $dest ]]; then
    if (( FORCE )); then
      if do_backup "$dest"; then
        write_cmd "$dest" "$src"
      fi
    else
      act skip "$dest: symlink, not a crew command file (use --force)"
    fi
    return
  fi
  if [[ -e $dest ]]; then
    if [[ ! -f $dest ]]; then    # dir, FIFO, socket, device — conflict, never read
      if (( FORCE )); then
        if do_backup "$dest"; then
          write_cmd "$dest" "$src"
        fi
      else
        act skip "$dest: not a regular file (use --force)"
      fi
      return
    fi
    if cmp -s -- "$dest" "$src"; then
      act ok "$dest"
    elif grep -qxF -- "$MARKER" "$dest"; then
      write_cmd "$dest" "$src"   # carries the marker: ours, safe to overwrite
    elif (( FORCE )); then
      if do_backup "$dest"; then
        write_cmd "$dest" "$src"
      fi
    else
      act skip "$dest: existing file without the crew marker (use --force)"
    fi
    return
  fi
  write_cmd "$dest" "$src"
}

# ------------------------------------------------------------------ harness map

# base dir that marks a harness as installed on this machine
harness_base() {
  case $1 in
    claude)   printf '%s\n' "$HOME/.claude" ;;
    agents)   printf '%s\n' "$HOME/.agents" ;;
    codex)    printf '%s\n' "$HOME/.codex" ;;
    opencode) printf '%s\n' "$HOME/.config/opencode" ;;
    cursor)   printf '%s\n' "$HOME/.cursor" ;;
  esac
}

install_one() {
  local name=$1 base link cmd='' src=''
  base=$(harness_base "$name")
  link=$base/skills/crew
  case $name in
    opencode) cmd=$base/command/crew.md;  src=$CREW_ROOT/harness/opencode-command.md ;;
    cursor)   cmd=$base/commands/crew.md; src=$CREW_ROOT/harness/cursor-command.md ;;
  esac

  if [[ ! -d $base ]]; then
    act skip "$name: not installed ($base missing)"
    return
  fi

  install_link "$link" "$CREW_ROOT"
  if [[ -n $cmd ]]; then
    install_cmd "$cmd" "$src"
  fi
}

# ------------------------------------------------------------------ uninstall

# uninstall_link <dest> <target> — remove only a symlink that resolves to <target>.
uninstall_link() {
  local dest=$1 target=$2
  [[ -L $dest ]] || return 0
  if points_to "$dest" "$target"; then
    act removed "$dest"
    if (( ! DRY_RUN )); then
      rm -- "$dest"
    fi
  fi
}

# uninstall_cmd <dest> — remove only a regular file (never a symlink) with the marker.
uninstall_cmd() {
  local dest=$1
  if [[ ! -L $dest && -f $dest ]] && grep -qxF -- "$MARKER" "$dest"; then
    act removed "$dest"
    if (( ! DRY_RUN )); then
      rm -- "$dest"
    fi
  fi
}

uninstall_one() {
  local name=$1 base link cmd=''
  base=$(harness_base "$name")
  link=$base/skills/crew
  case $name in
    opencode) cmd=$base/command/crew.md ;;
    cursor)   cmd=$base/commands/crew.md ;;
  esac
  uninstall_link "$link" "$CREW_ROOT"
  if [[ -n $cmd ]]; then
    uninstall_cmd "$cmd"
  fi
}

# ------------------------------------------------------------------ run

BIN_DEST=$HOME/.local/bin/crew
BIN_TARGET=$CREW_ROOT/bin/crew

if (( UNINSTALL )); then
  for h in "${SELECTED[@]}"; do
    uninstall_one "$h"
  done
  # the CLI link is harness-independent: drop it too, but only if it is ours
  uninstall_link "$BIN_DEST" "$BIN_TARGET"
else
  for h in "${SELECTED[@]}"; do
    install_one "$h"
  done
  if (( DO_BIN )); then
    install_link "$BIN_DEST" "$BIN_TARGET"
  fi
fi

printf 'next: %s/bin/crew doctor\n' "$CREW_ROOT"
