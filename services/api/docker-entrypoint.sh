#!/bin/sh
# Development entrypoint: brings the database up to date, then runs the command
# (the image's CMD by default). A failed migration stops the container instead
# of serving an outdated schema.
set -e

uv run alembic upgrade head

exec "$@"
