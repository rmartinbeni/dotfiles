#!/bin/bash
# Renders the chezmoi scripts for every system and profile and checks the result
set -uo pipefail

failed=0
for template in "$@"; do
  for os in darwin linux; do
    for profile in personal work; do
      data="{\"profile\":\"$profile\",\"chezmoi\":{\"os\":\"$os\"}}"
      if ! script=$(chezmoi execute-template --override-data "$data" <"$template"); then
        echo "$template does not render ($os, $profile)"
        failed=1
      elif [ -n "$script" ] && ! shellcheck - <<<"$script"; then
        echo "^ $template ($os, $profile)"
        failed=1
      fi
    done
  done
done
exit "$failed"
