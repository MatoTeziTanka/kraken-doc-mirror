#!/bin/bash
# kraken-docs-sync.sh - Mirror Kraken API documentation with change tracking
# Purpose: Fetch docs, detect changes, and optionally record in a knowledge graph
# Usage: ./kraken-docs-sync.sh [--force]
#
# Configuration via environment variables:
#   DOC_MIRROR_BASE  - Root directory of this tool (defaults to current directory)
#   GRAPH            - Path to a JSONL file for knowledge-graph integration (optional)
#
# Created: 2026-01-30

set -uo pipefail

# === CONFIGURATION ===
BASE="${DOC_MIRROR_BASE:-.}"
DATA_DIR="$BASE/data/kraken"
LOG_DIR="$BASE/logs"
GRAPH="${GRAPH:-}"
MANIFEST="$BASE/data/kraken/hashes.manifest"
CHANGELOG="$BASE/data/kraken/CHANGELOG.md"

# Kraken documentation URLs
declare -A PAGES=(
    # REST API
    ["rest-api/overview"]="https://docs.kraken.com/api/docs/guides/global-intro"
    ["rest-api/authentication"]="https://docs.kraken.com/api/docs/guides/authentication"
    ["rest-api/rate-limits"]="https://docs.kraken.com/api/docs/guides/rate-limits"
    ["rest-api/get-server-time"]="https://docs.kraken.com/api/docs/rest-api/get-server-time"
    ["rest-api/get-ticker"]="https://docs.kraken.com/api/docs/rest-api/get-ticker-information"
    ["rest-api/get-ohlc"]="https://docs.kraken.com/api/docs/rest-api/get-ohlc-data"
    ["rest-api/get-order-book"]="https://docs.kraken.com/api/docs/rest-api/get-order-book"
    ["rest-api/get-recent-trades"]="https://docs.kraken.com/api/docs/rest-api/get-recent-trades"
    ["rest-api/get-account-balance"]="https://docs.kraken.com/api/docs/rest-api/get-account-balance"
    ["rest-api/get-trade-balance"]="https://docs.kraken.com/api/docs/rest-api/get-trade-balance"
    ["rest-api/get-open-orders"]="https://docs.kraken.com/api/docs/rest-api/get-open-orders"
    ["rest-api/get-closed-orders"]="https://docs.kraken.com/api/docs/rest-api/get-closed-orders"
    ["rest-api/add-order"]="https://docs.kraken.com/api/docs/rest-api/add-order"
    ["rest-api/cancel-order"]="https://docs.kraken.com/api/docs/rest-api/cancel-order"
    ["rest-api/cancel-all-orders"]="https://docs.kraken.com/api/docs/rest-api/cancel-all-orders"

    # WebSocket API v2
    ["websocket/overview"]="https://docs.kraken.com/api/docs/websocket-v2/overview"
    ["websocket/authentication"]="https://docs.kraken.com/api/docs/websocket-v2/authentication"
    ["websocket/ticker"]="https://docs.kraken.com/api/docs/websocket-v2/ticker"
    ["websocket/ohlc"]="https://docs.kraken.com/api/docs/websocket-v2/ohlc"
    ["websocket/trade"]="https://docs.kraken.com/api/docs/websocket-v2/trade"
    ["websocket/book"]="https://docs.kraken.com/api/docs/websocket-v2/book"

    # Futures API (Derivatives)
    ["futures/overview"]="https://docs.kraken.com/api/docs/futures-api/overview"
    ["futures/authentication"]="https://docs.kraken.com/api/docs/futures-api/authentication"
    ["futures/instruments"]="https://docs.kraken.com/api/docs/futures-api/instruments"
    ["futures/orderbook"]="https://docs.kraken.com/api/docs/futures-api/orderbook"
    ["futures/ticker"]="https://docs.kraken.com/api/docs/futures-api/ticker"
    ["futures/trade-history"]="https://docs.kraken.com/api/docs/futures-api/trade-history"
    ["futures/accounts"]="https://docs.kraken.com/api/docs/futures-api/accounts"
    ["futures/send-order"]="https://docs.kraken.com/api/docs/futures-api/send-order"

    # Support Articles
    ["support/api-keys"]="https://support.kraken.com/hc/en-us/articles/360000919966-How-to-generate-an-API-key-pair"
    ["support/trading-fees"]="https://support.kraken.com/hc/en-us/articles/201893638-How-trading-fees-work-on-Kraken"
    ["support/staking"]="https://support.kraken.com/hc/en-us/articles/360037682011-Overview-of-On-chain-staking-on-Kraken"
    ["support/usdg-rewards"]="https://support.kraken.com/hc/en-us/articles/360061539411-USDG-Rewards"
    ["support/paper-trading"]="https://support.kraken.com/hc/en-us/articles/4411611892884-derivatives-paper-trading"
)

# === FUNCTIONS ===

log() {
    local msg="[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $1"
    echo "$msg"
    echo "$msg" >> "$LOG_DIR/kraken-sync.log"
}

get_hash() {
    echo "$1" | sha256sum | cut -d' ' -f1
}

get_file_hash() {
    if [[ -f "$1" ]]; then
        sha256sum "$1" | cut -d' ' -f1
    else
        echo ""
    fi
}

graph_change() {
    # Skip if graph integration is not configured
    [[ -z "$GRAPH" ]] && return 0
    [[ ! -f "$GRAPH" ]] && return 0

    local page="$1"
    local change_type="$2"
    local timestamp
    timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%6NZ)

    local node
    node=$(cat <<EOF
{"id": "doc-mirror-change-kraken-${page//\//-}-$timestamp", "kind": "doc-mirror-change", "source": "kraken", "page": "$page", "change_type": "$change_type", "timestamp": "$timestamp", "status": "active"}
EOF
)
    echo "$node" >> "$GRAPH"
}

fetch_page() {
    local name="$1"
    local url="$2"
    local out_file="$DATA_DIR/${name//\//_}.md"

    mkdir -p "$(dirname "$out_file")"

    local content
    content=$(curl -sL --max-time 30 "$url" 2>/dev/null)

    if [[ -z "$content" ]]; then
        log "WARN: Empty response from $url"
        return 1
    fi

    # Extract text content (basic HTML to text)
    local text
    text=$(echo "$content" | sed 's/<[^>]*>//g' | sed 's/&nbsp;/ /g' | sed 's/&amp;/\&/g' | sed 's/&lt;/</g' | sed 's/&gt;/>/g')

    echo "# $name" > "$out_file"
    echo "" >> "$out_file"
    echo "Source: $url" >> "$out_file"
    echo "Fetched: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$out_file"
    echo "" >> "$out_file"
    echo "$text" >> "$out_file"

    echo "$out_file"
}

# === MAIN ===

log "Starting Kraken documentation sync"
log "Base: $BASE"
log "Pages: ${#PAGES[@]}"

mkdir -p "$DATA_DIR" "$LOG_DIR"

# Initialize changelog if missing
if [[ ! -f "$CHANGELOG" ]]; then
    echo "# Kraken Documentation Changelog" > "$CHANGELOG"
    echo "" >> "$CHANGELOG"
    echo "Auto-generated by kraken-docs-sync.sh" >> "$CHANGELOG"
    echo "" >> "$CHANGELOG"
fi

# Initialize manifest if missing
touch "$MANIFEST"

FORCE=false
[[ "${1:-}" == "--force" ]] && FORCE=true

changed=0
added=0
unchanged=0

for name in "${!PAGES[@]}"; do
    url="${PAGES[$name]}"
    out_file="$DATA_DIR/${name//\//_}.md"

    old_hash=$(grep "^${name}:" "$MANIFEST" 2>/dev/null | cut -d: -f2 || echo "")

    if [[ "$FORCE" == "true" ]] || [[ -z "$old_hash" ]] || [[ ! -f "$out_file" ]]; then
        log "Fetching: $name"
        if fetch_page "$name" "$url" > /dev/null; then
            new_hash=$(get_file_hash "$out_file")

            if [[ -z "$old_hash" ]]; then
                log "  Added: $name"
                echo "## $(date -u +%Y-%m-%d) - Added $name" >> "$CHANGELOG"
                graph_change "$name" "added"
                ((added++))
            elif [[ "$old_hash" != "$new_hash" ]]; then
                log "  Changed: $name"
                echo "## $(date -u +%Y-%m-%d) - Updated $name" >> "$CHANGELOG"
                graph_change "$name" "changed"
                ((changed++))
            else
                ((unchanged++))
            fi

            # Update manifest
            sed -i "/^${name}:/d" "$MANIFEST" 2>/dev/null || true
            echo "${name}:${new_hash}" >> "$MANIFEST"
        fi
    else
        ((unchanged++))
    fi

    # Rate limit
    sleep 0.5
done

log "Sync complete: $added added, $changed changed, $unchanged unchanged"

# Graph sync run summary
if [[ -n "$GRAPH" ]] && [[ -f "$GRAPH" ]]; then
    timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%6NZ)
    echo "{\"id\": \"doc-sync-run-kraken-$timestamp\", \"kind\": \"doc-sync-run\", \"source\": \"kraken\", \"pages\": ${#PAGES[@]}, \"added\": $added, \"changed\": $changed, \"unchanged\": $unchanged, \"timestamp\": \"$timestamp\", \"status\": \"complete\"}" >> "$GRAPH"
fi
