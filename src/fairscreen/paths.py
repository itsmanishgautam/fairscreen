"""Canonical filesystem locations for FairScreen.

Import these constants instead of hardcoding paths anywhere else.
"""

from pathlib import Path

PROJECT_ROOT: Path = Path(__file__).resolve().parents[2]

DATA_DIR: Path = PROJECT_ROOT / "data"
RAW_DIR: Path = DATA_DIR / "raw"              # untouched downloads (DATA-01)
INTERIM_DIR: Path = DATA_DIR / "interim"      # parsed + PII-scrubbed (DATA-02/03)
PROCESSED_DIR: Path = DATA_DIR / "processed"  # model-ready tables

MODELS_DIR: Path = PROJECT_ROOT / "models"
REPORTS_DIR: Path = PROJECT_ROOT / "reports"

_ALL_DIRS = (RAW_DIR, INTERIM_DIR, PROCESSED_DIR, MODELS_DIR, REPORTS_DIR)


def ensure_dirs() -> None:
    """Create all project data/output directories. Safe to call repeatedly."""
    for d in _ALL_DIRS:
        d.mkdir(parents=True, exist_ok=True)


if __name__ == "__main__":
    ensure_dirs()
    for d in _ALL_DIRS:
        print(d.relative_to(PROJECT_ROOT))