"""Keep the original stand-alone Blender command for Sam's three outfits."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "trail/source"))
from build_neighbors import build

if __name__ == "__main__":
    build("sam")
