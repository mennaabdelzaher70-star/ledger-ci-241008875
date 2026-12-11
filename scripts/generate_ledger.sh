#!/usr/bin/env bash

maintainer_id="241008875"
high_value_limit=750
target_dir="${1:-batches}"

if [[ ! -d "$target_dir" ]]; then
    echo "Error: Directory not found: $target_dir" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if [[ ${#csv_files[@]} -eq 0 ]]; then
    echo "Error: No CSV files found in $target_dir" >&2
    exit 1
fi

total=0
approved_volume=0
issues=0
high_value=0

declare -A category_count
declare -A category_approved
declare -A category_issues

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        ((total += 1))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((issues += 1))
        fi

        if (( amount > high_value_limit )); then
            ((high_value += 1))
        fi

        ((category_count["$category"] += 1))

        if [[ "$status" == "APPROVED" ]]; then
            ((category_approved["$category"] += amount))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            ((category_issues["$category"] += 1))
        fi
    done < "$filepath"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value"
echo
echo "## Breakdown by Category"

{
    for category in "${!category_count[@]}"; do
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
} | sort
