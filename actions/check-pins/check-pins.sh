#!/usr/bin/env bash
# A consumer pins infrastructure-reusables in four places, and none of them can
# take a variable:
#   - the flake input in <flake_dir>/flake.nix
#   - its lock, <flake_dir>/flake.lock
#   - the ?ref= of each OpenTofu module source under <tofu_dir>
#   - the @ref of each GitHub Actions step under <workflows_dir> that uses
#     this repository's actions
# The script fails when they name different tags. Then the NixOS modules, the
# OpenTofu modules that install them and the actions that run OpenTofu come
# from one release. If the flake input names another tag than the lock, Nix
# locks the input again at build time, to the commit the tag then names. So
# the script checks the flake input too.
#
# It needs GNU grep (-P). macOS's grep has no -P: run it with
# `nix shell nixpkgs#gnugrep -c ...` there.
set -euo pipefail

flake_dir=${1:-nixos}
tofu_dir=${2:-tofu}
workflows_dir=${3:-.github/workflows}

lock=$(jq -r .nodes.reusables.original.ref "$flake_dir/flake.lock")

# The flake input can give the tag as a path (.../<tag>) or as ?ref=<tag>.
# The script fails if it finds neither. Otherwise a URL in another form would
# skip the comparison, and the check would pass.
input=$(grep -HnoP 'github:angel-penchev/infrastructure-reusables(/|\?ref=)\K[^"?/&]+' "$flake_dir/flake.nix") || {
  echo "::error file=$flake_dir/flake.nix::no infrastructure-reusables input with a tag in the URL"
  exit 1
}

status=0
while IFS=: read -r file line ref; do
  if [[ $ref != "$lock" ]]; then
    echo "::error file=$file,line=$line::infrastructure-reusables $ref here, $lock in $flake_dir/flake.lock"
    status=1
  fi
done < <(
  printf '%s\n' "$input"
  if [[ -d $tofu_dir ]]; then
    grep -rnoP --include='*.tf' 'infrastructure-reusables(\.git)?//[^"?]*\?ref=\K[^"&]+' "$tofu_dir" || true
  fi
  grep -rnoP 'uses: *angel-penchev/infrastructure-reusables/[^@ ]*@\K[^ #]+' "$workflows_dir" || true
)

if [[ $status == 0 ]]; then
  echo "infrastructure-reusables: $lock everywhere"
fi
exit $status
