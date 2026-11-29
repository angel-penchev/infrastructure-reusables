#!/usr/bin/env bash
# Reports the OpenTofu check blocks that failed, for the tofu-plan and
# tofu-apply actions. A failed check block is only a warning, so OpenTofu goes
# on, and the warning is easy to miss in a long plan. This reads the results
# that OpenTofu records, from the saved plan after a plan, or from the state
# after an apply:
#   report-checks.sh <working directory> [<saved plan>]
# It prints a warning annotation for each failed check, writes the list as
# Markdown to $RUNNER_TEMP/tofu-checks.md for the comment, and writes
# failed=<count> to $GITHUB_OUTPUT. It does not fail the step. If OpenTofu
# cannot show the results, it prints a warning and reports no failed check.
set -uo pipefail

working_directory=$1
plan=${2:-}
list=$RUNNER_TEMP/tofu-checks.md
: >"$list"

# tofu show -json prints every value, secrets included, so only the check
# results come out of jq.
if ! failed=$(tofu -chdir="$working_directory" show -json -no-color ${plan:+"$plan"} |
  jq -c '[.checks[]? | select(.status == "fail" or .status == "error") | {
    address: .address.to_display,
    status,
    message: ([.instances[]?.problems[]?.message] | join(" ")
      | if . == "" then "OpenTofu gave no message; see its output." else . end)
  }]'); then
  echo "::warning title=OpenTofu checks::OpenTofu could not show the check results, so this run reports no failed check."
  echo "failed=0" >>"$GITHUB_OUTPUT"
  exit 0
fi

echo "failed=$(jq length <<<"$failed")" >>"$GITHUB_OUTPUT"

# A workflow command encodes %, CR and LF in its message.
jq -r '.[] | "\(.address) (\(.status)): \(.message)"
  | gsub("%"; "%25") | gsub("\r"; "%0D") | gsub("\n"; "%0A")
  | "::warning title=OpenTofu check failed::" + .' <<<"$failed"
jq -r '.[] | "- `\(.address)` (\(.status)): \(.message | gsub("[\r\n]+"; " "))"' <<<"$failed" >"$list"
