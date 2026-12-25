mk(){ out=$1; shift; S=""; for c in "$@"; do S="$S"$'\n'"male|${M:-w_dante}|$c|${A:-25}"$'\n'"female|${F:-w_bella}|$c|${A:-25}"; done
SPEC="$S" COLS=${C:-10} CELL_W=${W:-160} CELL_H=${H:-250} FOCUS="0.95 2.15" OUT=/tmp/sh_$out.png bash /home/claude/work/film.sh >/dev/null; }
