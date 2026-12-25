#!/bin/bash

# Start SearXNG Docker containers for development
# This script provides a convenient way to start the SearXNG service

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Starting SearXNG development environment..."

# Check if Docker is running
if ! docker info >/dev/null 2>&1; then
    echo "Error: Docker is not running. Please start Docker first."
    exit 1
fi

# Load a local .env if present (gitignored). Empty values count as unset.
if [ -f "../../.env" ]; then
    set -a
    # shellcheck disable=SC1091
    . "../../.env"
    set +a
fi

if [ -z "${SEARXNG_SECRET:-}" ]; then
    if command -v openssl >/dev/null 2>&1; then
        SEARXNG_SECRET="$(openssl rand -hex 32)"
    else
        SEARXNG_SECRET="$(dd if=/dev/urandom bs=32 count=1 2>/dev/null | xxd -p -c 64)"
    fi
    export SEARXNG_SECRET
    echo "Generated an ephemeral SEARXNG_SECRET for this session."
    echo "Set SEARXNG_SECRET in .env (see .env.example) to persist it across restarts."
fi

# Pull pinned images
echo "Pulling pinned SearXNG and Redis images..."
docker-compose pull

# Start services
echo "Starting SearXNG and Redis services..."
docker-compose up -d

# Wait for services to be healthy
echo "Waiting for services to become healthy..."
timeout=60
elapsed=0

while [ $elapsed -lt $timeout ]; do
    if docker-compose ps -q searxng | xargs docker inspect --format='{{.State.Health.Status}}' | grep -q "healthy"; then
        echo "SearXNG is healthy and ready!"
        echo "SearXNG is available at: http://127.0.0.1:8080"
        echo "Health check endpoint: http://127.0.0.1:8080/healthz"
        exit 0
    fi

    echo "Waiting for SearXNG to become healthy... ($elapsed/${timeout}s)"
    sleep 5
    elapsed=$((elapsed + 5))
done

echo "Warning: SearXNG may not be fully ready yet. Check with: docker-compose logs searxng"
echo "Access SearXNG at: http://127.0.0.1:8080"
