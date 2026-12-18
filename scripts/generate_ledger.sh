#!/usr/bin/env bash
CARD_NUMBER=1234567890123456
target_dir="${1:-batches}"
maintainer_id="221018204"
high_value_limit=700

if [[ ! -d "$target_dir" ]]; then
    echo "Error: Directory not found" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if [[ "${#csv_files[@]}" -eq 0 ]]; then
    echo " Error: No CSV files found" >&2
    exit 1
fi
total_tx=0
approved_volume=0
issues=0
high_value_tx=0
declare -A cat_tx
declare -A cat_approved
declare -A cat_issues
for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount || [[ -n "$tx_id" ]]; do
        ((total_tx++))
        ((cat_tx["$category"]++))
        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
             cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
        else
            ((issues++))
             ((cat_issues["$category"]++))
        fi
        if (( amount > high_value_limit )); then
            ((high_value_tx++))
        fi
    done < "$filepath"
done
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo ""
echo "## Breakdown by Category"
for category in "${!cat_tx[@]}"; do
    echo "$category"
done | sort | while read -r category; do
    count=${cat_tx["$category"]}
    apporved=${cat_approved["$category"]:-0}
    category_issues=${cat_issues["$category"]:-0}
    if (( category_issues > 0)); then
        label="REVIEW"
    else
        label="CLEAR"
    fi
    printf -- '-%s: %s transactions ($%s approved, %s issues) [%s]\n' "$category" "$count" "${cat_approved[$category]:-0}" "$category_issues" "$label"
done
