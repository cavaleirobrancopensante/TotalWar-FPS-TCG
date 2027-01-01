#!/bin/bash
# Is it really modular? For each module: copy the game, take that module out (and whatever needs it), and run the checks.
# tools/without.sh            every module in turn
# tools/without.sh trade      only without trade
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.." || exit 1
bad=0
for m in ${@:-$(ls -d modules/*/ | xargs -n1 basename)}; do
	t=$(mktemp -d)
	# the heavy files are linked, not copied
	for f in * .godot; do case $f in modules|build|test) ;; .godot) cp -r .godot "$t/";; *) ln -s "$PWD/$f" "$t/$f";; esac; done
	cp -r modules test "$t/"
	out=" $m "
	rm -r "$t/modules/$m"
	again=1
	while [ $again = 1 ]; do
		again=0
		for o in "$t"/modules/*/; do
			n=$(basename "$o")
			for x in $out; do
				if grep -qE "^func needs.*\"$x\"" "$o/module.gd" 2>/dev/null; then rm -r "$o"; out="$out$n "; again=1; break; fi
			done
		done
	done
	$GODOT --headless --path "$t" --import > "$t/log" 2>&1
	QUICK=1 timeout 400 $GODOT --headless --fixed-fps 60 --path "$t" res://test/check.tscn >> "$t/log" 2>&1
	if grep -q "^PASSED" "$t/log" && ! grep -q "SCRIPT ERROR" "$t/log"; then echo "ok       without$out"
	else echo "BROKEN   without$out"; grep -E "SCRIPT ERROR|FAIL|PROBLEMS" "$t/log" | head -12; bad=1; fi
	rm -rf "$t"
done
exit $bad
