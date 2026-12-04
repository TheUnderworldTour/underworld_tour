#!/usr/bin/env python3
"""Convert a MIDI file into a simplified rhythm-game chart: [[beat, lane, length], ...]

Simplifications:
  * Chords are limited to --max-chord notes (default 2: lowest + highest pitch).
  * Fast passages (notes <= --fast-gap steps apart) become single taps that
    shift one lane per note, following the pitch direction.
  * Short notes become taps, long ones are capped (--min-hold / --max-hold).

Usage:
    python midi_to_map.py song.mid chart.json --track 1
"""
import argparse
import json
import sys
from bisect import bisect_right


# --------------------------------------------------------------------------
# MIDI reading
# --------------------------------------------------------------------------
def extract_notes(mid, track_index=None, channel=None, include_drums=False):
    """Return a list of (start_tick, end_tick, pitch)."""
    notes = []
    for i, track in enumerate(mid.tracks):
        if track_index is not None and i != track_index:
            continue
        tick = 0
        active = {}
        for msg in track:
            tick += msg.time
            if msg.type not in ("note_on", "note_off"):
                continue
            if channel is not None and msg.channel != channel:
                continue
            if msg.channel == 9 and not include_drums and channel is None:
                continue
            key = (msg.channel, msg.note)
            if msg.type == "note_on" and msg.velocity > 0:
                active.setdefault(key, []).append(tick)
            else:
                starts = active.get(key)
                if starts:
                    notes.append((starts.pop(0), tick, msg.note))
        for (_ch, pitch), starts in active.items():
            for start in starts:
                notes.append((start, tick, pitch))
    return notes


# --------------------------------------------------------------------------
# Conversion (no mido dependency, so it can be tested on its own)
# --------------------------------------------------------------------------
def build_lane_mapper(pitches, lanes):
    """pitch -> lane, splitting pitches into equally populated bands."""
    ordered = sorted(pitches)
    n = len(ordered)
    thresholds = [ordered[min(n - 1, (n * k) // lanes)] for k in range(1, lanes)]
    return lambda p: min(lanes - 1, bisect_right(thresholds, p))


def reduce_chord(pitch_lengths, max_chord):
    """Keep at most max_chord (pitch, length) pairs, spread from low to high."""
    items = sorted(pitch_lengths.items())
    if len(items) <= max_chord:
        return items
    if max_chord == 1:
        return [items[-1]]  # the top note carries the melody
    last = len(items) - 1
    idx = sorted({round(k * last / (max_chord - 1)) for k in range(max_chord)})
    return [items[i] for i in idx]


def spread_lanes(lanes_wanted, lanes):
    """Give each chord note its own lane, nudging collisions to a free neighbour."""
    used, result = set(), []
    for want in lanes_wanted:
        for offset in sorted(range(-lanes, lanes + 1), key=abs):
            cand = want + offset
            if 0 <= cand < lanes and cand not in used:
                used.add(cand)
                result.append(cand)
                break
    return result


def convert_notes(notes, ticks_per_beat, subdivision=4, lanes=4, max_chord=2,
                  fast_gap=2, min_hold=8, max_hold=6):
    if not notes:
        return []
    tps = ticks_per_beat / subdivision  # ticks per chart step

    # 1. quantize and group simultaneous notes into events
    by_beat = {}
    for start, end, pitch in notes:
        beat = int(round(start / tps))
        length = max(1, int(round((end - start) / tps)))
        slot = by_beat.setdefault(beat, {})
        slot[pitch] = min(slot.get(pitch, length), length)
    # every note kept from a chord shares the chord's full (longest) length
    events = []
    for beat, slot in sorted(by_beat.items()):
        shared = max(slot.values())
        events.append((beat, [(p, shared) for p, _ in reduce_chord(slot, max_chord)]))

    lane_of = build_lane_mapper([p for _, ch in events for p, _ in ch], lanes)

    # 2. find fast runs: consecutive events closer than fast_gap steps
    in_run = [False] * len(events)
    for i in range(len(events) - 1):
        if events[i + 1][0] - events[i][0] <= fast_gap:
            in_run[i] = in_run[i + 1] = True

    rows = {}  # (beat, lane) -> length

    def add(beat, lane, length):
        if length < min_hold:
            length = 1
        length = min(length, max_hold)
        key = (beat, lane)
        rows[key] = min(rows.get(key, length), length)

    prev_pitch = prev_lane = None
    for (beat, chord), fast in zip(events, in_run):
        if fast:
            pitch = chord[-1][0]  # top note only, always a tap
            if prev_lane is None:
                lane = lane_of(pitch)
            else:
                step = (pitch > prev_pitch) - (pitch < prev_pitch)
                lane = prev_lane + step      # same pitch -> same lane
                if not 0 <= lane < lanes:    # bounce off the edge
                    lane = prev_lane - step
            rows[(beat, lane)] = 1
            prev_pitch, prev_lane = pitch, lane
        else:
            chosen = spread_lanes([lane_of(p) for p, _ in chord], lanes)
            for (_, length), lane in zip(chord, chosen):
                add(beat, lane, length)
            prev_pitch = prev_lane = None  # a run restarts after a slow note

    out = [[b, l, ln] for (b, l), ln in rows.items()]
    out.sort(key=lambda r: (r[0], r[1]))

    # 3. keep a one-step gap before the next note in the same lane
    next_in_lane = {}
    for row in reversed(out):
        beat, lane, length = row
        nxt = next_in_lane.get(lane)
        if nxt is not None and beat + length >= nxt:
            row[2] = max(1, nxt - beat - 1)
        next_in_lane[lane] = beat

    # 4. trimming can shorten only one lane of a chord; make the chord match again
    shortest = {}
    for beat, _lane, length in out:
        shortest[beat] = min(shortest.get(beat, length), length)
    for row in out:
        row[2] = shortest[row[0]]
    return out


def main():
    ap = argparse.ArgumentParser(description="Convert MIDI to a simplified [beat, lane, length] chart")
    ap.add_argument("midi")
    ap.add_argument("output")
    ap.add_argument("--subdivision", type=int, default=4, help="steps per quarter note (default 4)")
    ap.add_argument("--lanes", type=int, default=4)
    ap.add_argument("--max-chord", type=int, default=2, help="max simultaneous notes (default 2)")
    ap.add_argument("--fast-gap", type=int, default=2,
                    help="notes this many steps apart or closer form a fast run (default 2)")
    ap.add_argument("--min-hold", type=int, default=8, help="shorter notes become taps (default 8 = half note)")
    ap.add_argument("--max-hold", type=int, default=32, help="cap on hold length (default 32)")
    ap.add_argument("--track", type=int, default=None)
    ap.add_argument("--channel", type=int, default=None)
    ap.add_argument("--include-drums", action="store_true")
    args = ap.parse_args()

    if min(args.lanes, args.max_chord, args.subdivision, args.max_hold) < 1:
        sys.exit("--lanes, --max-chord, --subdivision, and --max_hold must be >=1")

    if args.lanes < args.max_chord:
        sys.exit("--max_chord may not exceed --lanes")

    import mido
    mid = mido.MidiFile(args.midi)
    notes = extract_notes(mid, args.track, args.channel, args.include_drums)
    rows = convert_notes(notes, mid.ticks_per_beat, args.subdivision, args.lanes,
                         args.max_chord, args.fast_gap, args.min_hold, args.max_hold)
    if not rows:
        sys.exit("No notes found. Check --track/--channel/--include-drums.")

    with open(args.output, "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(r) for r in rows) + "\n]\n")
    holds = sum(1 for r in rows if r[2] > 1)
    print(f"Wrote {len(rows)} notes ({holds} holds) to {args.output}; last beat {rows[-1][0]}")


if __name__ == "__main__":
    main()