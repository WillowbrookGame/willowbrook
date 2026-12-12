"""Run with Blender in background mode from this checkout."""
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import build_wardrobe as kit

kit.build(here.parent / "pieces.glb")
