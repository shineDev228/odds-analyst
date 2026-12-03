# syntax=docker/dockerfile:1.7
# ---------------------------------------------------------------------------
# ODDS ANALYST — image de l'API FastAPI
#
# Le contexte de construction est le dossier apps/api. Le code est copié sous
# /srv/app/apps/api afin de conserver l'arborescence attendue par
# app.core.config (la racine du projet est déduite par parents[4]).
#
# L'environnement virtuel vit hors du dossier de travail (/opt/venv) : le
# montage du code source en développement ne masque donc pas les dépendances.
# ---------------------------------------------------------------------------

FROM ghcr.io/astral-sh/uv:python3.12-bookworm-slim

# --no-dev en production ; la surcouche docker-compose.dev.yml passe "" pour
# installer aussi pytest, ruff et mypy.
ARG UV_SYNC_FLAGS="--no-dev"

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    PATH="/opt/venv/bin:$PATH"

WORKDIR /srv/app/apps/api

# Les dépendances forment une couche stable : elle n'est reconstruite que si
# pyproject.toml ou uv.lock changent.
COPY pyproject.toml uv.lock .python-version ./
RUN uv sync --frozen --no-install-project $UV_SYNC_FLAGS

COPY . .

RUN groupadd --system app \
    && useradd --system --gid app --home-dir /srv/app --shell /bin/false app \
    && mkdir -p /srv/app/data/local/csv \
    && chown -R app:app /srv/app

COPY --chown=app:app docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

USER app

EXPOSE 8000

ENTRYPOINT ["sh", "/usr/local/bin/docker-entrypoint.sh"]
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--forwarded-allow-ips", "*"]
