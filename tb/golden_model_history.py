#!/usr/bin/env python3
"""Independent golden reference model for maf_history (4-stage 8-bit shift register).

Generates deterministic test vectors mirroring all 13 scenarios of the original
Moving Average Filter group project (Moving_Average_Filter_READMEs/tb/golden_model.py),
recording the exact expected four-stage history [hist[0], hist[1], hist[2], hist[3]]
and oldest_sample (= hist[3]) at every reset, hold, and shift cycle.
"""

from pathlib import Path
from random import Random


def shift_register_step(hist, rst_n, do_add, new_sample):
    if not rst_n:
        return [0, 0, 0, 0]
    if do_add:
        return [new_sample & 0xFF, hist[0], hist[1], hist[2]]
    return list(hist)


def emit_scenario(name, samples):
    hist = [0, 0, 0, 0]
    yield f"scenario 0 0 0 0 0 {name}"
    hist = shift_register_step(hist, 0, 0, 0)
    yield f"reset 0 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
    for sample in samples:
        if sample is None:
            for _ in range(3):
                hist = shift_register_step(hist, 1, 0, 0)
                yield f"hold 0 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
        else:
            # Emulate FSM cadence: IDLE (hold), SUB_OLD (hold, oldest_sample read),
            # ADD_NEW (shift with do_add=1), OUTPUT (hold).
            hist = shift_register_step(hist, 1, 0, sample)
            yield f"hold {sample} {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
            hist = shift_register_step(hist, 1, 0, sample)
            yield f"hold {sample} {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
            hist = shift_register_step(hist, 1, 1, sample)
            yield f"shift {sample} {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
            hist = shift_register_step(hist, 1, 0, sample)
            yield f"hold {sample} {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
    hist = shift_register_step(hist, 1, 0, 0)
    yield f"hold 0 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"


def generate_vectors():
    rng = Random(0xA5D16)
    scenarios = {
        "reset_warm_start": [4, 8, 12, 16, 20],
        "constant_zero": [0] * 8,
        "constant_max": [255] * 8,
        "step": [0] * 4 + [200] * 5 + [0] * 5,
        "impulse": [0, 0, 255, 0, 0, 0, 0, 0],
        "alternating": [0, 255] * 6,
        "arithmetic_boundaries": [0, 1, 254, 255, 255, 255, 255, 255, 254, 1, 0],
        "random_seed_A5D16": [rng.randrange(256) for _ in range(512)],
        "back_to_back": [13, 27, 94, 23, 155, 91, 0, 6],
        "idle_gaps": [None, 21, None, 90, None, 0, None, 255, None, 72, None],
    }

    for name, samples in scenarios.items():
        yield from emit_scenario(name, samples)

    # Mid-processing synchronous reset scenarios matching group FSM phases
    for phase_holds, phase_name in enumerate(("SUB_OLD", "ADD_NEW", "OUTPUT")):
        hist = [0, 0, 0, 0]
        yield f"scenario 0 0 0 0 0 reset_in_{phase_name}"
        hist = shift_register_step(hist, 0, 0, 0)
        yield f"reset 0 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
        # Load initial sample 255 before interruption
        hist = shift_register_step(hist, 1, 1, 255)
        yield f"shift 255 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
        for _ in range(phase_holds):
            hist = shift_register_step(hist, 1, 0, 128)
            yield f"hold 128 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
        hist = shift_register_step(hist, 0, 1 if phase_name == "ADD_NEW" else 0, 200)
        yield f"reset 200 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
        for sample in (20, 60):
            hist = shift_register_step(hist, 1, 0, sample)
            yield f"hold {sample} {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
            hist = shift_register_step(hist, 1, 1, sample)
            yield f"shift {sample} {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"
        hist = shift_register_step(hist, 1, 0, 0)
        yield f"hold 0 {hist[0]} {hist[1]} {hist[2]} {hist[3]} -"


if __name__ == "__main__":
    out_path = Path(__file__).with_name("test_vectors_history.txt")
    lines = list(generate_vectors())
    out_path.write_text("\n".join(lines) + "\n", encoding="ascii")
    print(f"Generated {len(lines)} vector lines -> {out_path}")
