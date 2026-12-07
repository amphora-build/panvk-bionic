#!/usr/bin/env bash
# Track non-kbase shared-file churn since the pinned JimVulkan baseline commit.
# Helps keep future Mesa 27/28 rebases conflict-free by isolating kbase code under
# src/panfrost/lib/kmod/kbase* and packaging/docs/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BASE="${1:-58f2c55}"
BUDGET="${SHARED_LINE_BUDGET:-400}"

if ! git rev-parse --verify "${BASE}^{commit}" >/dev/null 2>&1; then
    echo "error: base commit '$BASE' not found" >&2
    exit 1
fi

STATS="$(git diff --numstat "${BASE}..HEAD" -- \
    ':!packaging/**' ':!docs/**' ':!.github/**' ':!README.md' \
    ':!src/panfrost/lib/kmod/kbase*' ':!src/panfrost/vulkan/kbase/**')"

TOTAL=0
echo "Shared-file diff vs $BASE (budget: <= $BUDGET changed lines):"
while IFS=$'\t' read -r add del path; do
    [ -z "${path:-}" ] && continue
    [ "$add" = "-" ] && continue
    sum=$((add + del))
    TOTAL=$((TOTAL + sum))
    printf '  +%s -%s  %s\n' "$add" "$del" "$path"
done <<< "$STATS"

echo "Total shared-file churn: $TOTAL / $BUDGET lines"
if [ "$TOTAL" -gt "$BUDGET" ]; then
    echo "WARNING: shared-file churn exceeds budget ($TOTAL > $BUDGET); keep kbase logic isolated!" >&2
    exit 1
fi
