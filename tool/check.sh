#!/usr/bin/env bash
# Runs every check that needs no device, in order, and stops at the first
# failure:
#
#   flutter analyze → flutter test → supabase db reset → supabase test db
#   → the live integration suite (flutter test -t integration)
#
# Needs the local Supabase stack running (`supabase start`) and
# env/local.ios.json with the anon key from `supabase status`. The reset
# wipes local data back to supabase/seed.sql.
#
# Flutter: $FLUTTER if set, else `flutter` on PATH, else
# ~/development/flutter/bin/flutter.
#
#   tool/check.sh
#   FLUTTER=/path/to/flutter tool/check.sh
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ -n "${FLUTTER:-}" ]]; then
  flutter_bin="$FLUTTER"
elif command -v flutter >/dev/null 2>&1; then
  flutter_bin="$(command -v flutter)"
else
  flutter_bin="$HOME/development/flutter/bin/flutter"
fi
if [[ ! -x "$flutter_bin" ]]; then
  echo "check.sh: flutter not found (set FLUTTER or add it to PATH)" >&2
  exit 1
fi

env_file="env/local.ios.json"
if [[ ! -f "$env_file" ]]; then
  echo "check.sh: $env_file is missing (see CLAUDE.md, Required local setup)" >&2
  exit 1
fi

health_url="http://127.0.0.1:55321/auth/v1/health"

step() { printf '\n==> %s\n' "$*"; }

step "flutter analyze"
"$flutter_bin" analyze

step "flutter test"
"$flutter_bin" test

step "supabase db reset"
# A template with X's works with both BSD (macOS) and GNU mktemp.
tmp_dir="${TMPDIR:-/tmp}"
reset_log="$(mktemp "${tmp_dir%/}/wisefox-db-reset.XXXXXX")"
if ! supabase db reset >"$reset_log" 2>&1; then
  cat "$reset_log" >&2
  echo "check.sh: supabase db reset failed (log: $reset_log)" >&2
  exit 1
fi
rm -f "$reset_log"
# The reset restarts the stack's services; wait until auth answers 200 again
# (Kong returns 502/503 while GoTrue is still starting).
for _ in $(seq 1 60); do
  code="$(curl -s -o /dev/null -w '%{http_code}' "$health_url" || true)"
  [[ "$code" == "200" ]] && break
  sleep 2
done
if [[ "$code" != "200" ]]; then
  echo "check.sh: $health_url did not return 200 after the reset (last: $code)" >&2
  exit 1
fi

step "supabase test db"
supabase test db

step "live integration suite"
"$flutter_bin" test -t integration --run-skipped -j 1 \
  --dart-define-from-file="$env_file"

printf '\nAll checks passed.\n'
