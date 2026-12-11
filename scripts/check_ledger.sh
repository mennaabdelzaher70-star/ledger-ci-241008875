#!/bin/bash

set -e

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "Starting Ledger Quality Checks..."

# Phase 1: Structure Check
echo "Phase 1: Checking project structure"

required_paths=(
    "batches"
    "scripts"
    "tests/sample_batches"
    "tests/expected_output.txt"
)

for path in "${required_paths[@]}"; do
    if [[ ! -e "$BASE_DIR/$path" ]]; then
        echo "Missing: $path"
        exit 1
    fi
done

echo "Structure check passed"

# Phase 2: Script Check
echo "Phase 2: Checking scripts"

for script in generate_ledger.sh check_ledger.sh; do
    file="$BASE_DIR/scripts/$script"

    [[ -f "$file" ]]
    [[ -x "$file" ]]

    head -n 1 "$file" | grep -q '^#!/bin/bash$'
    bash -n "$file"
done

echo "Script check passed"

# Phase 3: Secret Scan
echo "Phase 3: Scanning for secrets"

if grep -R -n -E 'CARD_NUMBER=|CVV=|SECRET_KEY=' \
    "$BASE_DIR/batches" "$BASE_DIR/scripts" \
    --exclude=check_ledger.sh; then
    echo "Secret detected"
    exit 1
fi

echo "Secret scan passed"

# Phase 4: CSV Validation
echo "Phase 4: Validating CSV files"

for file in "$BASE_DIR"/batches/*.csv; do
    [[ -s "$file" ]] || {
        echo "Empty CSV: $file"
        exit 1
    }

    while IFS=, read -r tx_id category status amount; do
        [[ -n "$tx_id" && -n "$category" ]]
        [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]
        [[ "$amount" =~ ^[0-9]+$ ]]
    done < "$file"

done

echo "CSV validation passed"

# Phase 5: Functional Test
echo "Phase 5: Running functional test"

TEMP_OUTPUT="$(mktemp)"

bash "$BASE_DIR/scripts/generate_ledger.sh" \
    "$BASE_DIR/tests/sample_batches" > "$TEMP_OUTPUT"

diff -u "$BASE_DIR/tests/expected_output.txt" "$TEMP_OUTPUT"

rm -f "$TEMP_OUTPUT"

echo "All quality checks passed!"
