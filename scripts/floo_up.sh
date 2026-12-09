#!/bin/bash

############################################################################
#
#    Agno Floo Setup (first-time provisioning + deploy)
#
#    Usage: ./scripts/floo_up.sh
#    Redeploy: run ./scripts/floo_up.sh again after changing .env.production
#
#    Floo is managed through its MCP server / API rather than a CLI, so this
#    script does the local half of the Railway flow: it validates your
#    credentials, maps the Floo managed Postgres connection onto the DB_*
#    variables Dash already reads, writes the merged production env to
#    .env.floo, and prints the exact deploy step to run through Floo.
#
#    Prerequisites:
#      - A Floo account and API key: export FLOO_KEY=<your key>
#        (used as `Authorization: Bearer $FLOO_KEY` against
#         https://api.getfloo.com/mcp and the Floo API)
#      - A Floo managed Postgres database for Dash, with the pgvector
#        extension enabled (Dash stores knowledge in PgVector tables).
#        Export its connection as FLOO_DB_HOST / FLOO_DB_PORT /
#        FLOO_DB_USER / FLOO_DB_PASS / FLOO_DB_DATABASE, or put those
#        variables in .env.production.
#      - OPENAI_API_KEY set in .env.production or the environment
#
############################################################################

set -e

# Colors
DIM='\033[2m'
BOLD='\033[1m'
NC='\033[0m'

# Load .env.production if it exists
if [[ -f .env.production ]]; then
    set -a
    source .env.production
    set +a
    echo -e "${DIM}Loaded .env.production${NC}"
fi

# Preflight
if [[ -z "$FLOO_KEY" ]]; then
    echo "FLOO_KEY not set. Export your Floo API key or add it to .env.production."
    echo "See: https://getfloo.com/docs/guides/mcp"
    exit 1
fi

if [[ -z "$OPENAI_API_KEY" ]]; then
    echo "OPENAI_API_KEY not set. Add to .env.production or export it."
    exit 1
fi

if [[ -z "$FLOO_DB_HOST" ]]; then
    echo "FLOO_DB_HOST not set. Provision a Floo managed Postgres database"
    echo "(pgvector extension enabled) and export its connection as FLOO_DB_*."
    exit 1
fi

echo ""
echo -e "${BOLD}Writing merged production env to .env.floo...${NC}"
echo ""

# Dash reads DB_* (see db/session.py and the README env table). Point them at
# the Floo managed Postgres instance, mirroring how railway_up.sh points them
# at pgvector.railway.internal. The source .env.production is left untouched,
# and .env.floo holds secrets, so keep it out of git like .env.production.
{
    grep -v -E '^(DB_HOST|DB_PORT|DB_USER|DB_PASS|DB_DATABASE|DB_DRIVER|WAIT_FOR_DB)=' .env.production 2>/dev/null || true
    echo "DB_HOST=${FLOO_DB_HOST}"
    echo "DB_PORT=${FLOO_DB_PORT:-5432}"
    echo "DB_USER=${FLOO_DB_USER:-ai}"
    echo "DB_PASS=${FLOO_DB_PASS:-ai}"
    echo "DB_DATABASE=${FLOO_DB_DATABASE:-ai}"
    echo "DB_DRIVER=postgresql+psycopg"
    echo "WAIT_FOR_DB=True"
    echo "PORT=8000"
} > .env.floo

echo -e "${BOLD}Deploying application...${NC}"
echo ""
echo "Floo deploys are driven through the Floo MCP server"
echo "(https://api.getfloo.com/mcp, Authorization: Bearer \$FLOO_KEY) or the"
echo "Floo API. From your agent, with FLOO_KEY set:"
echo ""
echo -e "${DIM}  1. Create or select the 'dash' app (config: floo.json in this repo)."
echo "  2. Set the variables from .env.floo as the app's env / secrets."
echo "  3. Deploy: Floo builds the repo Dockerfile and runs"
echo "     'uvicorn app.main:app --host 0.0.0.0 --port 8000'."
echo -e "  4. Note the public Floo URL of the app for the JWT step in the README.${NC}"
echo ""
echo -e "${BOLD}Done.${NC} Env written to .env.floo."
echo -e "${DIM}Once deployed, generate data inside the running app:"
echo "  python scripts/generate_data.py"
echo "  python scripts/load_knowledge.py"
echo -e "See the 'Deploy to Floo' section of the README for the JWT key steps.${NC}"
echo ""
