"""i18n minimal pour les réponses backend (FR par défaut, EN en secours).

Décision Phase 1 (choix non trivial, brief demandait de trancher et
d'expliquer brièvement) : fichiers JSON à clés plates (`"auth.xxx"`) plutôt
qu'une lib comme `babel`/`gettext` — largement suffisant pour un nombre de
messages encore restreint, zéro dépendance supplémentaire, et trivial à
étendre (juste ajouter des clés) au fur et à mesure des phases suivantes.
"""

import json
from pathlib import Path

from fastapi import Header

from app.core.config import settings

_LOCALES_DIR = Path(__file__).parent.parent / "locales"
_SUPPORTED_LOCALES = {"fr", "en"}

_translations: dict[str, dict[str, str]] = {}
for _locale in _SUPPORTED_LOCALES:
    with open(_LOCALES_DIR / f"{_locale}.json", encoding="utf-8") as f:
        _translations[_locale] = json.load(f)


def translate(key: str, locale: str) -> str:
    """Renvoie le message traduit pour `key`.

    Repli sur le français si la langue demandée n'est pas supportée, puis
    sur la clé elle-même si le message est manquant (pour ne jamais planter
    sur une clé oubliée — mieux vaut un texte imparfait qu'une 500).
    """
    if locale not in _SUPPORTED_LOCALES:
        locale = settings.default_locale

    return _translations[locale].get(key) or _translations[settings.default_locale].get(
        key, key
    )


def get_locale(accept_language: str | None = Header(default=None)) -> str:
    """Dépendance FastAPI : déduit la langue depuis l'en-tête Accept-Language.

    Ne fait qu'une lecture simple du premier code langue (ex. "en-CA,en;q=0.9"
    -> "en") — un vrai parsing des poids q= n'apporte rien de plus tant que
    seuls FR/EN sont supportés (exigence légale québécoise, voir brief Phase 0).
    """
    if not accept_language:
        return settings.default_locale

    primary = accept_language.split(",")[0].strip().split("-")[0].lower()
    return primary if primary in _SUPPORTED_LOCALES else settings.default_locale
