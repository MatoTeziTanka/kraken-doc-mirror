# Kraken Doc Mirror

A lightweight bash tool that mirrors [Kraken API documentation](https://docs.kraken.com) locally, with automatic change detection and changelog generation.

**GitHub:** https://github.com/MatoTeziTanka/kraken-doc-mirror

## Why This Exists

- **Offline Access**: Read Kraken API docs without internet
- **Change Tracking**: Know when Kraken updates their documentation
- **Version History**: Maintain a changelog of documentation changes
- **LLM Context**: Feed complete, up-to-date docs into your AI workflows
- **Paper Trading Research**: Understand API capabilities for trading bot development

## Mirrored Sources

| Source | Pages | Description |
|--------|-------|-------------|
| REST API | 15 | Core trading endpoints |
| WebSocket API | 6 | Real-time data streams |
| Futures API | 8 | Derivatives trading |
| Support Articles | 5 | API keys, fees, staking, paper trading |

**Total: 34 documentation pages**

## Setup

```bash
# Clone the repository
git clone https://github.com/MatoTeziTanka/kraken-doc-mirror.git
cd kraken-doc-mirror

# Ensure sync script is executable
chmod +x bin/kraken-docs-sync.sh

# Create runtime directories
mkdir -p data/kraken logs

# Run sync
./bin/kraken-docs-sync.sh
```

## Configuration

Environment variables:

| Variable | Default | Description |
|----------|---------|-------------|
| `DOC_MIRROR_BASE` | `.` (current dir) | Root directory of this tool |
| `GRAPH` | (empty) | Optional path to JSONL knowledge graph |

## Usage

```bash
# Full sync
./bin/kraken-docs-sync.sh

# Force re-download all pages
./bin/kraken-docs-sync.sh --force

# With graph integration
export GRAPH="/path/to/nodes.jsonl"
./bin/kraken-docs-sync.sh
```

## Output

- `data/kraken/*.md` - Downloaded documentation pages
- `data/kraken/CHANGELOG.md` - Change history
- `data/kraken/hashes.manifest` - SHA-256 hashes for change detection
- `logs/kraken-sync.log` - Sync run logs

## Cron Setup

```bash
# Sync twice daily at 7 AM and 7 PM
0 7,19 * * * cd /opt/kraken-doc-mirror && ./bin/kraken-docs-sync.sh >> logs/cron.log 2>&1
```

## License

MIT
