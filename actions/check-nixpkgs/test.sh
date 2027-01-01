#!/usr/bin/env bash
# Runs check-nixpkgs.sh on made-up lock files. Each case names the date, the
# branch, the date of the locked commit and the words the output must have.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
ts() { jq -rn --arg d "$1T12:00:00Z" '$d | fromdateiso8601'; }

expect() { # exit status, today, branch, commit date, words
  local got=0 out
  jq -n --arg ref "$3" --argjson t "$(ts "$4")" '{root: "root", nodes: {
    root: {inputs: {nixpkgs: "nixpkgs", pinned: "pinned", other: "other"}},
    other: {inputs: {nixpkgs: "nixpkgs_2"}, original: {owner: "someone", repo: "other"}, locked: {lastModified: 0}},
    nixpkgs_2: {original: {owner: "NixOS", repo: "nixpkgs", ref: "nixos-20.05"}, locked: {lastModified: 0}},
    nixpkgs: {original: {owner: "NixOS", repo: "nixpkgs", ref: $ref}, locked: {lastModified: $t}},
    pinned: {original: {owner: "NixOS", repo: "nixpkgs", rev: "0"}, locked: {lastModified: 0}}
  }}' >"$dir/flake.lock"
  out=$("$here/check-nixpkgs.sh" "$dir/flake.lock" 21 21 "$(ts "$2")") || got=$?
  if [[ $got != "$1" || $out != *"$5"* || $out == *pinned* || $out == *20.05* ]]; then
    echo "::error::$2 $3 locked $4: status $got, expected $1 with \"$5\""
    echo "$out"
    exit 1
  fi
}

expect 0 2026-12-20 nixos-26.11 2026-12-10 "support ends 2027-06-30"
expect 0 2026-12-31 nixos-26.11 2026-12-10 "21 days old"
expect 1 2027-01-01 nixos-26.11 2026-12-10 "22 days old"
expect 0 2026-12-10 nixos-26.05 2026-12-09 "support ends 2026-12-31"
expect 1 2026-12-11 nixos-26.05 2026-12-10 "in 20 days, on 2026-12-31"
expect 1 2027-01-01 nixos-26.05 2026-12-30 "no security updates since 2026-12-31"
expect 0 2027-06-01 nixos-26.11-small 2027-05-30 "support ends 2027-06-30"
expect 1 2026-12-20 nixos-unstable 2026-12-19 "no known last day of support"

echo '{"root": "root", "nodes": {"root": {}}}' >"$dir/flake.lock"
if out=$("$here/check-nixpkgs.sh" "$dir/flake.lock"); then
  echo "::error::a lock with no nixpkgs branch passed"
  exit 1
fi
[[ $out == *"No input follows a nixpkgs branch."* ]]
echo "check-nixpkgs: all cases pass"
