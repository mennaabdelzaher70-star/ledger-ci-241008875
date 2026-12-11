#!/usr/bin/env bash

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
failures=0

check_structure() {
    local path
    echo "Phase 1: Checking project structure"

    for path in batches scripts tests/sample_batches; do
        if [[ ! -d "$BASE_DIR/$path" ]]; then
            echo "Missing directory: $path"
            ((failures += 1))
        fi
    done

    if [[ ! -f "$BASE_DIR/tests/expected_output.txt" ]]; then
        echo "Missing file: tests/expected_output.txt"
        ((failures += 1))
    fi
}

check_scripts() {
    local script first_line
    local found=0
    echo "Phase 2: Checking scripts"

    for script in "$BASE_DIR"/scripts/*.sh; do
        [[ -f "$script" ]] || continue
        found=1
        first_line="$(head -n 1 "$script")"

        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "Invalid shebang: $script"
            ((failures += 1))
        fi

        if [[ ! -x "$script" ]]; then
            echo "Script is not executable: $script"
            ((failures += 1))
        fi

        if ! bash -n "$script"; then
            echo "Syntax error: $script"
            ((failures += 1))
        fi
    done

    if [[ "$found" -eq 0 ]]; then
        echo "No shell scripts found"
        ((failures += 1))
    fi
}

check_secrets() {
    local output result
    echo "Phase 3: Scanning for secrets"

    output="$(grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' \
        "$BASE_DIR/batches/" "$BASE_DIR/scripts/" 2>/dev/null)"
    result=$?

    if [[ "$result" -eq 0 ]]; then
        echo "Secret detected:"
        echo "$output"
        ((failures += 1))
    elif [[ "$result" -gt 1 ]]; then
        echo "Secret scan could not be completed"
        ((failures += 1))
    fi
}

check_batches() {
    local file tx_id category status amount extra
    local found=0
    echo "Phase 4: Validating CSV files"

    for file in "$BASE_DIR"/batches/*.csv; do
        [[ -f "$file" ]] || continue
        found=1

        if [[ ! -s "$file" ]]; then
            echo "Empty CSV: $file"
            ((failures += 1))
            continue
        fi

        while IFS=, read -r tx_id category status amount extra; do
            if [[ -z "$tx_id"||  -z "$category"||  -n "$extra" ]]; then
                echo "Invalid columns or empty field in $file"
                ((failures += 1))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "Invalid status in $file: $status"
                ((failures += 1))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( amount <= 0 )); then
                echo "Invalid amount in $file: $amount"
                ((failures += 1))
            fi
        done < "$file"
    done

    if [[ "$found" -eq 0 ]]; then
        echo "No CSV files found in batches"
        ((failures += 1))
    fi
}

check_functional_test() {
    echo "Phase 5: Running functional test"

    if ! diff -u \
        <("$BASE_DIR/scripts/generate_ledger.sh" "$BASE_DIR/tests/sample_batches") \
        "$BASE_DIR/tests/expected_output.txt"; then
        echo "Functional test failed"
        ((failures += 1))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if [[ "$failures" -eq 0 ]]; then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
