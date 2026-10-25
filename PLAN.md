# PLAN

## Aim

Record electrical signals from houseplants with an OpenBCI Cyton, understand what we
are actually measuring, and eventually turn them into sound in Ableton.

## Stages

1. **Get a signal.** GUI → LSL → MATLAB. Check it is plant, not electrode drift or mains.
2. **Find good settings.** Electrode type and placement, reference/bias, gain, controls.
3. **Characterise.** Baseline behaviour over hours; responses to touch, light, watering.
4. **Go direct.** Replace the GUI with BrainFlow (MATLAB or Python).
5. **Sonify.** Map features to MIDI/OSC for Ableton (likely via Max for Live or OSC).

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

- 2026-10-25: Start with the OpenBCI GUI + LSL into MATLAB; BrainFlow later.
- 2026-10-25: Recordings saved as .mat (v7.3, written every 10 s) in `data/raw/<date>/`,
  with a CSV log of settings.

## Status

- [x] Project skeleton, recorder (`record_lsl.m`), quick-look analysis (`quicklook.m`)
- [ ] Install liblsl-Matlab
- [ ] First test: GUI synthetic mode → MATLAB, to check the pipeline
- [ ] Noise floor: board with inputs shorted / electrodes on a wet sponge
- [ ] First pothos recording
