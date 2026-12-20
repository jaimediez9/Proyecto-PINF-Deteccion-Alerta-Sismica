"""Reexporta el modelo único de app/models/terremoto.py."""
import sys
from pathlib import Path

_BACKEND = Path(__file__).resolve().parents[2]  # .../src/backend
if str(_BACKEND) not in sys.path:
    sys.path.insert(0, str(_BACKEND))

from app.models.terremoto import Terremoto  # noqa: E402,F401