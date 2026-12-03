#!/bin/sh
# ---------------------------------------------------------------------------
# Point d'entrée du conteneur API.
#
# 1. Attend que PostgreSQL accepte les connexions.
# 2. Applique les migrations Alembic (idempotent).
# 3. Démarre la commande fournie (uvicorn par défaut).
#
# Le script est lancé avec « sh » : il n'a pas besoin du bit exécutable, ce qui
# évite les surprises lors d'un clone sous Windows.
# ---------------------------------------------------------------------------

set -eu

echo "Attente de PostgreSQL…"
attempt=0
until python - >/dev/null 2>&1 <<'PY'
from app.db.session import engine

with engine.connect():
    pass
PY
do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 60 ]; then
        echo "PostgreSQL injoignable après 120 secondes." >&2
        exit 1
    fi
    sleep 2
done

echo "Application des migrations Alembic…"
alembic upgrade head

echo "Démarrage de l'API…"
exec "$@"
