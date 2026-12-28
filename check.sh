#!/bin/bash
set -e; export RUNNER_TEMP=${RUNNER_TEMP:-$(mktemp -d)} CGO_ENABLED=1; S=$(date +%s)
go build -tags netgo,osusergo,static_link -ldflags "-s -w -extldflags \"-static\"" -o /tmp/gortex-static ./cmd/gortex/ 2>&1 | tail -3; echo "RESULT first build $(( $(date +%s) - S )) s"; S=$(date +%s)
cat > /tmp/step.sh <<"EOS"
set -o pipefail
go build -tags netgo,osusergo,static_link \
  -ldflags '-s -w -extldflags "-static" -dumpdep' \
  -o /dev/null ./cmd/gortex/ > "$RUNNER_TEMP/kept.txt" 2>&1 || { tail -50 "$RUNNER_TEMP/kept.txt"; exit 1; }
# An empty or unreadable list must not pass.
grep -q -- '-> main\.main' "$RUNNER_TEMP/kept.txt"
grep -q '<UsedInIface>' "$RUNNER_TEMP/kept.txt"
if grep -E '<ReflectMethod>$|-> text/template\.\(\*Template\)\.execute' "$RUNNER_TEMP/kept.txt"; then
  echo "::error::These calls make the linker keep every exported method. Use fmt or strings instead of a template, and constant method names."
  exit 1
fi
EOS
set +e; bash -e /tmp/step.sh; echo "RESULT step exit $? in $(( $(date +%s) - S )) s, lines $(wc -l < $RUNNER_TEMP/kept.txt), main $(grep -c -- "-> main\.main" $RUNNER_TEMP/kept.txt), flags $(grep -c "<UsedInIface>" $RUNNER_TEMP/kept.txt)"
