#!/usr/bin/env python3
"""Generate a random energy storm wave file in project format.

Format:
- First line: number of particles
- Next lines: "<position> <energy>" for each particle
"""

from __future__ import annotations

from pathlib import Path
import random

# Generation constants
NUM_PARTICLES = 5
LAYER_SIZE = 1_000_000
MIN_ENERGY = 20
MAX_ENERGY = 150
OUTPUT_FILE = Path(__file__).resolve().parents[1] / "test_files" / "t1_w1"

def validate_constants() -> None:
    """Validate generation constants before producing output."""
    if NUM_PARTICLES < 0:
        raise ValueError("NUM_PARTICLES must be >= 0")
    if LAYER_SIZE <= 0:
        raise ValueError("LAYER_SIZE must be > 0")
    if MIN_ENERGY < 1:
        raise ValueError("MIN_ENERGY must be >= 1")
    if MAX_ENERGY < MIN_ENERGY:
        raise ValueError("MAX_ENERGY must be >= MIN_ENERGY")


def generate_particles() -> list[tuple[int, int]]:
    """Return a list of (position, energy) pairs with configured ranges."""
    particles: list[tuple[int, int]] = []
    for _ in range(NUM_PARTICLES):
        position = random.randint(0, LAYER_SIZE - 1)
        energy = random.randint(MIN_ENERGY, MAX_ENERGY)
        particles.append((position, energy))
    return particles


def write_wave_file(output_path: Path, particles: list[tuple[int, int]]) -> None:
    """Write particles in the format expected by the C implementations."""
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("w", encoding="utf-8") as wave_file:
        wave_file.write(f"{len(particles)}\n")
        for position, energy in particles:
            wave_file.write(f"{position} {energy}\n")


def main() -> None:
    validate_constants()
    particles = generate_particles()
    write_wave_file(OUTPUT_FILE, particles)
    print(
        "Generated random wave:",
        f"path={OUTPUT_FILE}",
        f"particles={len(particles)}",
        f"position_range=[0,{LAYER_SIZE - 1}]",
        f"energy_range=[{MIN_ENERGY},{MAX_ENERGY}]",
    )


if __name__ == "__main__":
    main()