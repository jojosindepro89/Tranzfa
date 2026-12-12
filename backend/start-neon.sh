#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

if [ ! -f ".env.neon" ]; then
  echo "Missing backend/.env.neon. Create it with your Neon connection string first."
  exit 1
fi

set -a
if [ -f ".env" ]; then
  # shellcheck disable=SC1091
  source .env
fi
# shellcheck disable=SC1091
source .env.neon
set +a

if [ -z "${NEON_DATABASE_URL:-}" ]; then
  echo "NEON_DATABASE_URL is empty in backend/.env.neon. Paste your Neon connection URL there and retry."
  exit 1
fi

if [ -z "${JAVA_HOME:-}" ] || [ ! -x "${JAVA_HOME}/bin/java" ]; then
  if [ -x "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java" ]; then
    export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  fi
fi

exec ./mvnw spring-boot:run
