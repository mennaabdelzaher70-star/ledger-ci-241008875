#!/bin/bash
CARD_NUMBER=TEST_ONLY
MAINTAINER_ID="241008875"
HIGH_VALUE_LIMIT=750

TARGET_DIR="${1:-batches}"

if [[ ! -d "$TARGET_DIR" ]]; then
    echo "Error: Directory not found"
    exit 1
fi

CSV_FILES=("$TARGET_DIR"/*.csv)

if [[ ! -f "${CSV_FILES[0]}" ]]; then
    echo "Error: No CSV files found"
    exit 1
fi

total=0
approved_volume=0
issues=0
high_value=0

declare -A category_count
declare -A category_approved
declare -A category_issues

for file in "${CSV_FILES[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        ((total++))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((issues++))
        fi

        if (( amount > HIGH_VALUE_LIMIT )); then
            ((high_value++))
        fi

        ((category_count["$category"]++))

        if [[ "$status" == "APPROVED" ]]; then
            ((category_approved["$category"] += amount))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((category_issues["$category"]++))
        fi
    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$HIGH_VALUE_LIMIT): $high_value"
echo
echo "## Breakdown by Category"

for category in $(printf '%s\n' "${!category_count[@]}" | sort); do
    count=${category_count["$category"]}
    approved=${category_approved["$category"]:-0}
    issue_count=${category_issues["$category"]:-0}

    if (( issue_count > 0 )); then
        result="REVIEW"
    else
        result="CLEAR"
    fi

    echo "-$category: $count transactions (\$$approved approved, $issue_count issues) [$result]"
done
