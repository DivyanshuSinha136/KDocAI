#!/bin/sh
# Run every KDocAI test.  Usage: tests/run_all.sh   (needs `kcs` on PATH; KCS_FLAGS=--check adds runtime checks,
# but KGPU itself wraps integers on purpose in its kernel cache, so --check is only meaningful on the host-only tests)
set -e
cd "$(dirname "$0")/.."
export KDAI_HOME="${TMPDIR:-/tmp}/kdai_test_home"
fail=0
for t in tests/test_core.kc tests/t_util.kc tests/t_compute.kc tests/t_model.kc tests/t_train_parity.kc tests/t_session.kc; do
    echo "== $t"
    kcs run $KCS_FLAGS -I deps/kgpu "$t" > /tmp/kdai_test_out.txt 2>&1 || { cat /tmp/kdai_test_out.txt; echo "FAILED: $t"; fail=1; continue; }
    tail -3 /tmp/kdai_test_out.txt
done
[ $fail -eq 0 ] && echo "all test files passed" || { echo "some test files failed"; exit 1; }
