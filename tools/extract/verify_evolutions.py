"""Compatibility entry point for the evolution art verifier and generator."""
import runpy
from pathlib import Path
runpy.run_path(str(Path(__file__).with_name("build_evolution_art.py")), run_name="__main__")
