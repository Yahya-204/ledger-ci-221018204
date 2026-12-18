#!/usr/bin/env bash

errors=0

pass() {
    echo "[PASS] $1"
}

fail() {
    echo "[FAIL] $1"
    errors=$((errors + 1))
}

echo "===== Payment Ledger CI Checks ====="

# 1. Check project structure
structure_ok=true

for path in batches scripts tests tests/sample_batches \
    batches/batch1.csv batches/batch2.csv \
    scripts/generate_ledger.sh \
    tests/sample_batches/sample.csv \
    tests/expected_output.txt; do

    if [[ ! -e "$path" ]]; then
        echo "Missing: $path"
        structure_ok=false
    fi
done

if [[ "$structure_ok" == true ]]; then
    pass "Project structure"
else
    fail "Project structure"
fi

# 2. Check scripts
scripts_ok=true

for file in scripts/generate_ledger.sh scripts/check_ledger.sh; do
    if [[ ! -f "$file" ]] || [[ ! -x "$file" ]] ||
       [[ "$(head -n 1 "$file")" != "#!/usr/bin/env bash" ]] ||
       ! bash -n "$file"; then
        scripts_ok=false
    fi
done

if [[ "$scripts_ok" == true ]]; then
    pass "Script validation"
else
    fail "Script validation"
fi

# 3. Check sensitive data
if grep -RniE 'CARD_NUMBER=|CVV=|SECRET_KEY=' \
    batches scripts/generate_ledger.sh; then
    fail "Sensitive data check"
else
    pass "Sensitive data check"
fi

# 4. Check CSV batches
batches_ok=true
shopt -s nullglob
files=(batches/*.csv)

if [[ ${#files[@]} -eq 0 ]]; then
    batches_ok=false
fi

for file in "${files[@]}"; do
    if [[ ! -s "$file" ]] || ! awk -F',' '
        NF != 4 { bad=1 }
        $1 == "" || $2 == "" { bad=1 }
        $3 !~ /^(APPROVED|DECLINED|FLAGGED)$/ { bad=1 }
        $4 !~ /^[0-9]+$/ || $4+0 <= 0 { bad=1 }
        END { if (NR == 0 || bad) exit 1 }
    ' "$file"; then
        echo "Invalid batch: $file"
        batches_ok=false
    fi
done

if [[ "$batches_ok" == true ]]; then
    pass "CSV batch validation"
else
    fail "CSV batch validation"
fi

# 5. Functional test
if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) \
    tests/expected_output.txt; then
    pass "Functional test"
else
    fail "Functional test"
fi

echo "===== Final Result ====="

if [[ "$errors" -eq 0 ]]; then
    echo "All checks passed!"
    exit 0
else
    echo "$errors check(s) failed."
    exit 1
fi
