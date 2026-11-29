#!/usr/bin/env bash
# Install the meta-repo template into a directory.
# Copies template/ without overwriting existing files and appends missing .gitignore entries.
# The cartonaut addendum (AGENTS-cartonaut.md and the META_SUPERPOWERS switch in the justfile) is for
# workspaces whose agent uses the superpowers and cartonaut plugins. It is installed with --cartonaut and
# left out with --no-cartonaut. Without either option the script asks on a terminal, and otherwise keeps
# what the workspace's justfile already says (off by default).
# usage: install.sh [--cartonaut | --no-cartonaut] <target-dir>
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd -P)/template"

if [[ -t 1 ]]; then
    C_BOLD=$'\e[1m' C_DIM=$'\e[2m' C_RED=$'\e[31m' C_YELLOW=$'\e[33m' C_RESET=$'\e[0m'
else
    C_BOLD='' C_DIM='' C_RED='' C_YELLOW='' C_RESET=''
fi
die() {
    echo "${C_RED}error:${C_RESET} $*" >&2
    exit 1
}

usage="usage: install.sh [--cartonaut | --no-cartonaut] <target-dir>"
cartonaut="" # yes, no, or empty: ask, or keep what the workspace has
target=""
for arg in "$@"; do
    case $arg in
    --cartonaut) cartonaut=yes ;;
    --no-cartonaut) cartonaut=no ;;
    --superpowers | --no-superpowers)
        die "$arg was replaced by ${arg/superpowers/cartonaut}: the addendum now expects the cartonaut plugin as well ($usage)"
        ;;
    -*) die "unknown option: $arg ($usage)" ;;
    *)
        [[ -z $target ]] || die "$usage"
        target=$arg
        ;;
    esac
done
[[ -n $target ]] || die "$usage"
[[ -d $SRC ]] || die "template directory not found: $SRC"
TEMPLATE_REPO="$(dirname "$SRC")"
inside_template() {
    case "$1/" in "$TEMPLATE_REPO"/*) return 0 ;; esac
    return 1
}
[[ $target == /* ]] || target="$PWD/$target"
inside_template "$target" && die "target must be outside the template repository: $target"
created=""
[[ -d $target ]] || {
    mkdir -p "$target"
    created=1
}
DEST="$(cd "$target" && pwd -P)"
# Catch symlinks that resolve into the template repository
if inside_template "$DEST"; then
    [[ -n $created ]] && rmdir "$target"
    die "target must be outside the template repository: $DEST"
fi

echo "${C_BOLD}Installing into $DEST${C_RESET}"

# The switch is one line in the workspace's justfile, shipped commented out. It is named after what it
# turns on, the .superpowers links that wt-new creates.
SP_LINE='export META_SUPERPOWERS := "1"'
SP_FILE="AGENTS-cartonaut.md"

# Print the state of the switch: on, off (commented out), or none (no justfile, or one without the line).
sp_switch() {
    if [[ ! -f $DEST/justfile ]]; then
        echo none
    elif grep -qxF -- "$SP_LINE" "$DEST/justfile"; then
        echo on
    elif grep -qxF -- "# $SP_LINE" "$DEST/justfile"; then
        echo off
    else
        echo none
    fi
}

# Replace the line FROM with TO in the workspace's justfile, keeping the file's permissions.
set_sp_switch() {
    local tmp="$DEST/justfile.tmp.$$"
    awk -v from="$1" -v to="$2" '$0 == from { print to; next } { print }' "$DEST/justfile" >"$tmp" &&
        cat "$tmp" >"$DEST/justfile"
    rm -f "$tmp"
}

if [[ -z $cartonaut ]]; then
    # An installed workspace keeps its setting unless told otherwise
    cartonaut=no
    [[ $(sp_switch) == on ]] && cartonaut=yes
    if [[ -t 0 ]]; then
        if [[ $cartonaut == yes ]]; then hint="Y/n"; else hint="y/N"; fi
        read -r -p "Does the agent use the superpowers and cartonaut plugins? [$hint] " answer || answer=""
        case $answer in
        [Yy]*) cartonaut=yes ;;
        [Nn]*) cartonaut=no ;;
        esac
    fi
fi

skipped=()
while IFS= read -r -d '' rel <&3; do
    rel=${rel#./}
    [[ $rel == ".gitignore" || $(basename "$rel") == ".DS_Store" ]] && continue
    if [[ -e $DEST/$rel ]]; then
        echo "${C_YELLOW}skip${C_RESET}    $rel (exists)"
        skipped+=("$rel")
        continue
    fi
    if [[ $rel == "$SP_FILE" && $cartonaut == no ]]; then
        echo "${C_DIM}omit${C_RESET}    $rel (cartonaut not used)"
        continue
    fi
    mkdir -p "$(dirname "$DEST/$rel")"
    cp -p "$SRC/$rel" "$DEST/$rel"
    echo "${C_DIM}create${C_RESET}  $rel"
done 3< <(cd "$SRC" && find . -type f -print0 | sort -z)

# Turn the switch to match the answer. Only the switch line changes, in a justfile that has it.
sp_manual=""
case "$cartonaut:$(sp_switch)" in
yes:off)
    set_sp_switch "# $SP_LINE" "$SP_LINE"
    echo "${C_DIM}update${C_RESET}  justfile (.superpowers links on)"
    ;;
no:on)
    set_sp_switch "$SP_LINE" "# $SP_LINE"
    echo "${C_DIM}update${C_RESET}  justfile (.superpowers links off)"
    ;;
yes:none) sp_manual=1 ;;
esac

# Append .gitignore entries that are not already present, keeping existing content.
missing=()
while IFS= read -r line; do
    [[ -z $line || $line == \#* ]] && continue
    if [[ ! -f $DEST/.gitignore ]] || ! grep -qxF -- "$line" "$DEST/.gitignore"; then
        missing+=("$line")
    fi
done <"$SRC/.gitignore"
if [[ ${#missing[@]} -gt 0 ]]; then
    if [[ -s $DEST/.gitignore && -n $(tail -c 1 "$DEST/.gitignore") ]]; then
        echo >>"$DEST/.gitignore"
    fi
    {
        [[ -s $DEST/.gitignore ]] && echo
        echo "# meta-repo"
        printf '%s\n' "${missing[@]}"
    } >>"$DEST/.gitignore"
    echo "${C_DIM}update${C_RESET}  .gitignore (+${#missing[@]} entries)"
else
    echo "${C_DIM}keep${C_RESET}    .gitignore (entries already present)"
fi

if [[ ${#skipped[@]} -gt 0 ]]; then
    echo
    echo "${C_YELLOW}Some files already existed and were left untouched.${C_RESET}"
    echo "Compare them with $SRC and merge by hand if needed."
fi

if [[ -n $sp_manual ]]; then
    echo
    echo "${C_YELLOW}The justfile has no META_SUPERPOWERS switch.${C_RESET} Add this line to it so that wt-new links .superpowers:"
    echo "  $SP_LINE"
fi

if [[ $cartonaut == yes ]]; then
    sp_step="Append $SP_FILE to it, after the meta-repo instructions, then delete that file.
     Install the superpowers and cartonaut plugins, then ask the agent for cartonaut:setup in the workspace."
else
    sp_step="cartonaut is off; run install.sh --cartonaut on this directory to turn it on later."
fi
cat <<EOF

${C_BOLD}Next steps${C_RESET} (see README.md in the template for details):
  1. Adopt AGENTS-meta-repo.md as the workspace's CLAUDE.md or AGENTS.md.
     $sp_step
  2. List your repositories in repos.txt.
  3. Run 'just bootstrap' in $DEST.
EOF
if ! git -C "$DEST" rev-parse --git-dir >/dev/null 2>&1; then
    echo "  The target is not a git repository yet; run 'git init' there if you want to track the workspace."
fi
