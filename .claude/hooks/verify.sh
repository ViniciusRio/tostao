#!/usr/bin/env bash
# Checagem rápida do hook Stop, deste repositório (o kit não sobrescreve este arquivo).
# stdin: arquivos alterados. Sai 0 (ok), 3 (nada a checar) ou outro código (falha).
set -o pipefail
files=$(cat)
grep -qE '^(app/|gradle/|build\.gradle\.kts|settings\.gradle\.kts|gradle\.properties)' <<<"$files" || exit 3
./gradlew -q :app:testDebugUnitTest 2>&1 | tail -40
