#!/usr/bin/env bash
# Checks each of the flake's own inputs that follows a branch of nixpkgs. An
# input that names a commit is a deliberate pin and is not checked. Neither is
# a nixpkgs that only another input uses.
#
# NixOS supports YY.05 until 31 December of that year and YY.11 until 30 June
# of the next year. The script calculates the date from the branch name, so it
# needs no network. A branch with another name fails, because its last day of
# support is not known.
#
# The fourth argument sets the current time as a Unix timestamp, for the test.
set -euo pipefail

lock=${1:-nixos/flake.lock}
max_age=${2:-21}
min_support=${3:-21}
now=${4:-$(date +%s)}

report=$(jq -r --argjson now "$now" --argjson maxAge "$max_age" --argjson minSupport "$min_support" '
  def days: . / 86400 | floor;
  def supportEnd:
    capture("^nixos-(?<y>[0-9]{2})\\.(?<m>05|11)(-small)?$")
    | if .m == "05" then "20\(.y)-12-31" else "20\(.y | tonumber + 1)-06-30" end;
  . as $lock
  | [ (.nodes[.root].inputs // {}) | to_entries[]
    | select(.value | type == "string")
    | .key as $name
    | $lock.nodes[.value]
    | select((.original.repo // "" | ascii_downcase) == "nixpkgs" and .original.ref != null)
    | .original.ref as $ref
    | (($now - .locked.lastModified) | days) as $age
    | ([$ref | supportEnd][0]) as $end
    | "ok \($name): \($ref), \($age) days old, support ends \($end // "on an unknown date")",
      (select($age > $maxAge)
        | "error \($name) is \($age) days old, and the limit is \($maxAge). Its hosts miss the security updates since then."),
      (select($end == null)
        | "error \($name) follows \($ref), which has no known last day of support."),
      (select($end != null)
        | (($end + "T23:59:59Z" | fromdateiso8601) - $now | days) as $left
        | select($left < $minSupport)
        | if $left < 0
          then "error \($ref) (\($name)) has had no security updates since \($end). Move to the next release."
          else "error \($ref) (\($name)) gets its last security updates in \($left) days, on \($end). Move to the next release."
          end)
  ]
  | if length == 0 then "error No input follows a nixpkgs branch." else .[] end
' "$lock")

status=0
while read -r kind text; do
  if [[ $kind == error ]]; then
    echo "::error file=$lock::$text"
    status=1
  else
    echo "$text"
  fi
done <<<"$report"
exit $status
