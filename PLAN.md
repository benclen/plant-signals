# PLAN

## Aim

Record electrical signals from houseplants with an OpenBCI Cyton, understand what we
are actually measuring, and eventually turn them into sound in Ableton.

## Stages

1. **Get a signal.** BrainFlow → MATLAB. Check it is plant, not electrode drift or mains.
2. **Find good settings.** Electrode type and placement, reference/bias, gain, controls.
3. **Characterise.** Baseline behaviour over hours; responses to touch, light, watering.
4. **Sonify.** Map features to MIDI/OSC for Ableton (likely via Max for Live or OSC).

## What to expect (background)

- Plant electrical signals are mostly **slow**: resting/surface potentials drifting over
  minutes to hours, and action or variation potentials lasting seconds to minutes, with
  amplitudes of roughly tens of µV to tens of mV depending on electrodes and placement.
  Most of the interesting content is well below 1 Hz.
- So: record unfiltered (TimeSeriesRaw), record for a long time, and treat anything fast
  (especially 50 Hz and harmonics) as suspect until shown otherwise.
- Electrode–tissue junctions produce large, drifting DC offsets of their own. Controls
  are essential to separate plant activity from electrode chemistry.

## Decisions

- 2026-10-25: Record with BrainFlow directly from MATLAB (already installed, raw data,
  settings in code). GUI only for electrode setup; it must release the port first.
  `record_lsl.m` kept as a fallback (needs liblsl-Matlab, not installed).
- 2026-10-25: Gain and channel settings are sent from MATLAB at the start of each
  recording, not taken from the GUI. Unused channels are powered down.
- 2026-10-25: For BrainFlow recordings, time = sample number / fs (BrainFlow's
  timestamps jitter); dropped samples come from the Cyton sample counter.
- 2026-10-25: Default gain 8 (±562 mV): electrode offsets reached ~140 mV in the
  tissue control, ~70% of gain 24's range. Live plot shows a 5 Hz low-pass (display only).
- 2026-10-25: Recordings saved as .mat (v7.3, written every 10 s) in `data/raw/<date>/`,
  with a CSV log of settings.

## Status

- [x] Project skeleton, recorders, quick-look analysis
- [x] BrainFlow pipeline tested with the synthetic board
- [x] First test with the Cyton (COM5): wet tissue control (see notes)
- [x] Key-press markers work live
- [x] First pothos recording, bottom watering after 1 week dry
      (notes/2026-10-25_watering_analysis.md): potential fell ~1 mV below its trend
      3–23 min after watering, slope reversed; single run, no control yet
- [ ] Sham-watering and no-plant controls; repeat watering
- [x] Recorder file bloat fixed: caused by re-saving the markers table every 10 s (dead
      space in v7.3 files). Now only re-saved when a marker is added, and the file is
      compacted at the end. 174247 was 1.6 GB for 104 min; now ~16 MB
