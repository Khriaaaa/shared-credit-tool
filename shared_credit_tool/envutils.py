"""Small stdlib-only helpers shared across the package."""

from __future__ import annotations

ENV_PREFIX = "SHARED_CREDIT_TOOL"


def truthy_env(value: str | None) -> bool:
    return (value or "").strip().lower() in {"1", "true", "yes", "on"}
