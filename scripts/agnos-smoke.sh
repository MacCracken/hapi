#!/bin/sh
# agnos-smoke.sh — run hapi's `--agnos` build under mirshi.
#
# WHY THIS EXISTS
# Several audit findings (F-027, F-031/F-039, F-038, F-040, F-044, and
# ADR 0002's append-atomicity rationale) are target-conditional: they are
# properties of the agnos syscall ABI and cannot be observed from a Linux
# build. The 2026-08-25
# audit recorded them as "blocked on an agnos runner" — which was wrong.
# mirshi, the AGNOS->Linux syscall-translation supervisor, builds in this
# tree and runs an agnos-compiled static ELF as a native Linux process.
# There was no missing runner; nobody had wired it up.
#
# Usage:  sh scripts/agnos-smoke.sh [mirshi] [agnos-elf] [agnos-tests-elf]
# Exit:   0 all checks pass, 1 otherwise, 2 prerequisites missing (skip).
#
# Exit 2 is a SKIP, not a pass. Through 1.1.0 CI accepted it as a warning,
# and since the runner had no mirshi that meant every run skipped (F-043).
# CI now builds mirshi (scripts/build-mirshi.sh) and fails on any non-zero
# exit; the SKIP exists for dev boxes without a mirshi checkout.
#
# The tests ELF is tests/agnos.tcyr built with `--agnos` — the target-
# neutral suite that exercises hapi's agnos-conditional code paths directly.
# Checks 2-5 run the shipped binary's own verbs (1.7.2, on mirshi 1.13.1;
# before it mirshi passed no environment and they could not). `link` is not
# among them: without `--root` its scope here is the host's `/`, and with it
# mirshi does not serve symlink#63. The suite makes links in a scratch dir.
#
# mirshi is a supervisor, not the agnos kernel. It opens a directory without
# AO_DIRECTORY, which the kernel refuses, and it does not know power_source
# (#114), which the stdlib asks to tell a kernel with a working directory —
# so hapi takes the cwd from $PWD here, and from getcwd#113 on the kernel.
# A change to an agnos arm is run on a booted kernel too
# (docs/development/state.md, Harnesses).

set -e

MIRSHI="${1:-/home/macro/Repos/mirshi/build/mirshi}"
ELF="${2:-./build/hapi-agnos}"
TESTS="${3:-./build/hapi-agnos-tests}"

if [ ! -x "$MIRSHI" ]; then
    echo "SKIP: no mirshi at $MIRSHI"
    echo "  build it with: sh scripts/build-mirshi.sh <work-dir>   (as CI does)"
    exit 2
fi
if [ ! -x "$ELF" ]; then
    echo "SKIP: no agnos build at $ELF"
    echo "  build it with: cyrius build --agnos src/main.cyr build/hapi-agnos"
    exit 2
fi
if [ ! -x "$TESTS" ]; then
    echo "SKIP: no agnos test build at $TESTS"
    echo "  build it with: cyrius build --agnos tests/agnos.tcyr build/hapi-agnos-tests"
    exit 2
fi

FAIL=0
# Everything this script makes in /tmp goes when it exits, however it exits.
WORK=""; TLOG="${TMPDIR:-/tmp}/hapi-agnos-tests.$$"
trap 'rm -rf "$WORK" "$TLOG"' EXIT
# Absolute, because check 3 runs from another directory.
ELF="$(cd "$(dirname "$ELF")" && pwd)/$(basename "$ELF")"
MIRSHI="$(cd "$(dirname "$MIRSHI")" && pwd)/$(basename "$MIRSHI")"
run() { "$MIRSHI" "$ELF" "$@" 2>&1 | grep -v '^mirshi:' || true; }
# The same, confined to the scratch rootfs: `/` is $WORK/root.
run_in_root() { "$MIRSHI" --root "$WORK/root" "$ELF" "$@" 2>&1 | grep -v '^mirshi:' || true; }

echo "agnos smoke — $ELF under $MIRSHI"

# 1. The binary loads and the agnos arg reader works at all. This is the
#    floor: args_agnos.cyr reads argv off the SysV init stack through r15,
#    a scheme that has broken twice upstream, so proving argv arrives is
#    worth its own check.
ver=$(run --version | head -1)
case "$ver" in
    "hapi "*) echo "  ok    --version under mirshi: $ver" ;;
    *)        echo "  FAIL  --version returned: '$ver'"; FAIL=1 ;;
esac

# A rootfs holding one package, its header out of canonical order, and the
# link that package makes.
WORK=$(mktemp -d)
mkdir -p "$WORK/root/pkg"
printf '[package]\nversion = "1.0.0"\nname = "smoke"\n\n[[link]]\ntarget = ".f"\nsource = "f"\n' \
    > "$WORK/root/pkg/hapi.cyml"
echo x > "$WORK/root/pkg/f"
ln -s pkg/f "$WORK/root/.f"

# 2. The init environment arrives. agnos stages `HOME=/` and `PWD=/` at
#    exec, and mirshi stages the same since 1.13.1, so the default scope is
#    the root.
out=$(run_in_root list | head -1)
case "$out" in
    "scope: /") echo "  ok    \$HOME reaches the child: $out" ;;
    *)          echo "  FAIL  list returned: '$out'"; FAIL=1 ;;
esac

# 3. F-027 — a relative package argument resolves from the working
#    directory, to an absolute path. Run from a directory other than `/`, so
#    a cwd that fell back to the root cannot pass (F-112).
out=$(cd "$WORK/root" && run fmt pkg --check | head -1)
case "$out" in
    "$WORK/root/pkg/hapi.cyml: not formatted")
        echo "  ok    a relative package argument resolves from the working directory" ;;
    *)  echo "  FAIL  relative argument produced: '$out'"; FAIL=1 ;;
esac

# 4. The manifest writer: `fmt` locks the package directory, stages, and
#    renames over the manifest. The second run must find it canonical.
out=$(run_in_root fmt /pkg | head -1)
again=$(run_in_root fmt /pkg --check | head -1)
case "$out|$again" in
    "formatted /pkg/hapi.cyml|/pkg/hapi.cyml: already formatted")
        echo "  ok    fmt rewrites a manifest" ;;
    *)  echo "  FAIL  fmt returned: '$out', then '$again'"; FAIL=1 ;;
esac

# 5. status reads a link and its manifest row.
out=$(run_in_root status /pkg | tail -1)
case "$out" in
    "status 1 / 1 OK") echo "  ok    status sees the link: $out" ;;
    *)                 echo "  FAIL  status returned: '$out'"; FAIL=1 ;;
esac

# 6. Exit-code contract holds on agnos too.
"$MIRSHI" "$ELF" bogusverb > /dev/null 2>&1 && rc=0 || rc=$?
if [ "$rc" = "2" ]; then echo "  ok    unknown verb exits 2 on agnos"
else echo "  FAIL  unknown verb exited $rc, expected 2"; FAIL=1; fi

# 7. The agnos-conditional code paths, run on the target (tests/agnos.tcyr).
#    The summary line must report zero failures AND the binary must exit 0;
#    a crash mid-suite prints no summary, so neither alone is enough.
"$MIRSHI" "$TESTS" > "$TLOG" 2>&1 && trc=0 || trc=$?
summary=$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$TLOG" | tail -1)
case "$trc:$summary" in
    "0:"*" passed, 0 failed"*)
        echo "  ok    agnos-conditional paths on agnos: $summary" ;;
    *)
        echo "  FAIL  tests/agnos.tcyr under mirshi (exit $trc): '${summary:-no summary}'"
        grep -E 'FAIL:' "$TLOG" | sed 's/^/        /'
        FAIL=1 ;;
esac

if [ $FAIL -eq 0 ]; then echo "PASS: agnos smoke"; else echo "FAIL: agnos smoke"; fi
exit $FAIL
