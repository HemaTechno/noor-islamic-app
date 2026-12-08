#!/usr/bin/env bash
# One entry point for the emulator job: the mode decides which flow runs.
set -uo pipefail
case "${E2E_MODE:-gate}" in
  ui) exec bash scripts/ci/ui-moments-e2e.sh ;;
  *)  exec bash scripts/ci/permissions-e2e.sh ;;
esac
