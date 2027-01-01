#!/bin/bash
# Used by GitHub: puts a web build in its place on the gh-pages branch and leaves the other branches' pages alone.
# tools/publish.sh <folder, or "" to take the page away> <branch>
set -euo pipefail
from=$1; branch=$2
url=$(git remote get-url origin)
auth=$(git config --get-regexp '^http\..*extraheader$' | head -1 | cut -d' ' -f2- || true)
case $branch in
	main) ;;
	try/*) name=$(basename "$branch" | tr -cd 'A-Za-z0-9._-'); [[ -n $name && $name != .* ]] ;;
	*) echo "only main and try/ branches are published"; exit 1 ;;
esac
# another branch may publish at the same moment: then start again from what it left
for turn in 1 2 3 4 5; do
	site=$(mktemp -d)
	g() { git -C "$site" ${auth:+-c "http.https://github.com/.extraheader=$auth"} "$@"; }
	git init -q "$site"
	g remote add origin "$url"
	was=""
	if g fetch -q --depth 1 origin gh-pages; then g checkout -q FETCH_HEAD; was=$(g rev-parse FETCH_HEAD); fi
	if [ "$branch" = main ]; then
		find "$site" -mindepth 1 -maxdepth 1 ! -name .git ! -name try -exec rm -rf {} +
		to=$site
	else
		to=$site/try/$name
		rm -rf "$to"
	fi
	if [ -n "$from" ]; then mkdir -p "$to"; cp -r "$from"/. "$to"/; fi
	touch "$site/.nojekyll"
	# one commit without history, or the repository would grow by 125 MB every time
	g checkout -q --orphan fresh
	g add -A
	g -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" commit -q -m "Publish $branch"
	if g push -q --force-with-lease="gh-pages:$was" origin fresh:gh-pages; then exit 0; fi
	rm -rf "$site"
	sleep $((turn * 7))
done
exit 1
