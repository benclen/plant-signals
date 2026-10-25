# 2026-10-25: first pothos watering experiment — analysis

Code: `code/analysis/analyse_watering.m` (run `config` first). Figures and numbers:
`results/watering/` (`fig1`–`fig4`, `stats.txt`).

## Setup

- Golden pothos, soil dry > 1 week, pot on a dry tray.
- N1P gel pad leaf A; SRB2 gel pad leaf B ~10 cm along the vine; BIAS gel pad leaf C.
  Gain 8. Electrodes on ~1.5 h before the main recording.
- `165245`: 30 min before watering (the laptop slept after 30 min).
- `174247`: 104 min. Baseline 36 min, bottom watering 36.2–37.3 min (two pours: first
  `w` to last `e`), 67 min after. Its metadata notes say "water at ~50 min", which is
  out of date; the markers are correct.
- Data quality: 6 dropped samples in 104 min, no railing, signal within ±3.5 mV.
  2.3% of seconds flagged as disturbed (mostly the watering itself, and the end).

## Findings

1. **After watering, the leaf potential fell below its trend.** Before watering, both
   recordings follow one smooth settling curve (rising, slowing down). Fitted to all
   66 min of pre-watering data, the signal stays within ±0.11 mV of it (SD of 1-min
   means). After watering it drops **1.0 mV below the curve on average 3–23 min later**,
   reaching −1.75 mV at +20 min, then recovers over about an hour and ends slightly above.
   A plain linear trend from the last 20 min of baseline gives the same picture
   (−0.76 mV vs ±0.06 mV baseline wobble). → `fig2_trend_departure.png`
2. **The direction of drift reversed.** Before watering the 10-min slope was positive
   or flat in every window (−0.002 to +0.137 mV/min across both recordings, with the
   15.5-min step removed). It was clearly negative only after watering, for windows
   centred 1–21 min after it (lowest −0.077 mV/min). → `fig3_slope.png`
3. **No instant response.** The pours themselves moved the potential by only tens of µV.
   The decline starts within a few minutes after watering, with wave-like bumps every
   2–3 min on the way down. → `fig4_watering_zoom.png`
4. **Slow fluctuations grew, but steadily through the whole session, not because of
   watering.** First pass (windows containing the two big steps dropped) suggested a
   ~2× jump after watering. Revised analysis: both steps (15.5 min, +0.34 mV; 56.4 min,
   −0.21 mV) subtracted, so no windows are lost, and the earlier recording added as
   extra baseline. 20–100 s wobble, median of 5-min chunks: 4.3 µV (earlier recording)
   → 9.2 (baseline) → 16.5 (0–30 min after) → 23.6 µV (30–67 min after). It was
   already growing ×1.7 per 30 min before watering; after watering it sits at 0.9×
   that projection, within the pre-watering scatter (0.5–1.6×). Same for 2–20 s and
   100–500 s (1.1× and 1.3×). Cause unknown: electrode/leaf contact changing, time of
   day, or the plant. → `fig5_fluctuations.png`
5. **Your presence shows up in mains, not in the slow signal.** Mains pickup collapsed
   while you watered (you touching/near the plant) and is a good "someone is nearby"
   detector. The one big disturbance-linked step (+0.3 mV at 15.5 min) was removed for
   the trend fit.

## Caveats

- **One plant, one watering, no control.** The trend model is fitted to 66 min and
  extrapolated; the size of the effect depends on it (−0.76 to −1.04 mV). The
  reversal of slope does not.
- **Watering also changed the electrical setup.** Mains pickup rose 8% and stayed up
  once the soil was wet (669 → 723 µV rms): the plant's coupling to its surroundings
  changed. Some of the slow shift could be electrical rather than biological.
- **Electrode drying looks unlikely**: mains and 5–40 Hz noise stayed flat after
  watering (drying pads would push both up), but the late increase in fast fluctuations
  is unexplained.
- Unexplained sharp step of −0.2 mV at 56.4 min with no sign of a disturbance.

## Next experiments

- **Sham watering:** same routine, but pour into a separate tray or a cup next to the
  pot. Separates "you being there" from the water.
- **Water without a plant in the circuit:** electrodes on wet tissue, then wet the
  tissue's "soil" (e.g. a damp sponge it sits on). Tests the electrical explanation.
- **Repeat** on another dry day, ideally with a second channel on another leaf, to see
  whether the drop below trend and the slope reversal come back.
- **Longer baseline** (≥ 60 min) so the trend is better pinned down before the event.
