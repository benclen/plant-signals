# plant-signals 🌱⚡

A weekend side project: sticking EEG electrodes on a houseplant to see what it does.
The hardware is an OpenBCI Cyton board, i.e. kit made for brains, pointed at a golden
pothos instead. The long-term (very unserious) aim is to turn the signals into sound in
Ableton.

**Status: work in progress.** One plant and one proper experiment so far, with no
controls yet, so take the result below as "huh, interesting", not a finding.

## First result: the plant noticed it got watered

After a week without water, the pothos was bottom-watered (green bar) partway through
a recording. Electrodes were gel pads on two leaves about 10 cm apart along the vine.

![Leaf potential before and after watering](docs/watering.png)

*Top:* the potential settles slowly after the electrodes go on (that's electrode
chemistry, not the plant). An exponential settling curve is fitted to everything
before watering. *Bottom:* the departure from that curve. About 3–23 min after watering
the signal drops roughly 1 mV below the trend, around ten times the baseline wobble,
then recovers over the next hour.

Caveats: this is one recording. There's no sham-watering or no-plant control yet, and
electrode drift is the obvious alternative explanation. Those controls are next on the
list (see [`PLAN.md`](PLAN.md)). The full analysis is written up in
[`notes/2026-10-25_watering_analysis.md`](notes/2026-10-25_watering_analysis.md).

To reproduce the figure (the two recordings it uses are in `data/raw/2026-10-25/`):

```matlab
cd code
config
analyse_watering     % writes results/watering/fig1-5 and stats.txt
```

## How it works

Main pipeline: **Cyton → BrainFlow → MATLAB**. The OpenBCI GUI is used only to set up
and check electrodes. A fallback route through the GUI's LSL stream is kept
(`record_lsl.m`).

A few things that make plants different from brains:

- Plant signals are **slow**: mostly drifts over minutes to hours, well below 1 Hz.
  So recordings are saved unfiltered and DC-coupled, and anything fast (especially
  50 Hz mains) is treated as suspect.
- Electrode–tissue junctions produce large DC offsets of their own (~140 mV in a
  wet-tissue control), so the gain is turned down to 8 to avoid railing.
- Key presses during a recording drop event markers (`w` water, `t` touch, etc.), so
  the analysis knows when things happened.

## Contents

```
code/
  config.m                every path and parameter, in one struct `cfg`
  acquisition/
    record_brainflow.m    records from the Cyton via BrainFlow, with a live plot (main)
    record_lsl.m          records the OpenBCI GUI's LSL stream instead (fallback)
  analysis/
    quicklook.m           first look at a recording: raw, slow component, spectrum, summary
    analyse_watering.m    the watering analysis above
  helpers/
    load_recording.m      loads a recording (or the latest one)
    append_recording_log.m
    external/             third-party code (liblsl-Matlab, if used)
data/
  raw/<yyyy-mm-dd>/       one .mat per recording: <HHMMSS>_<label>.mat (only the two
                          watering recordings are in the repo)
  recording_log.csv       one line per recording (settings, duration, notes)
results/                  everything the analysis code produces
docs/                     the figure shown in this README
notes/                    dated session notes (lab-notebook style)
PLAN.md                   aims, decisions, status
```

## Requirements

- MATLAB R2024a with the Signal Processing Toolbox. That's all you need to run the
  analysis; the rest is only for recording.
- BrainFlow MATLAB binding (set its path in `cfg.brainflow_path` in `config.m`).
  Tested with BrainFlow 5.16.0.
- OpenBCI GUI (v6), for setting up electrodes.
- Only for `record_lsl.m`: [liblsl-Matlab](https://github.com/labstreaminglayer/liblsl-Matlab/releases)
  (`liblsl-Matlab-1.14.0-Win_amd64_R2020b.zip`), path in `cfg.lsl_path`.

## Recording

1. Optional: connect in the OpenBCI GUI to check the electrodes and signal. Then
   **stop the stream and end the session** in the GUI, which frees the dongle's port.
2. Check `cfg.board` in `config.m`: serial port (COM5), gain, channels in use,
   SRB2/bias.
3. In MATLAB:

   ```matlab
   cd code
   config        % once per MATLAB session: puts the code on the path
   record_brainflow('pothos_ch1_gel', 'Plant', 'golden pothos', ...
       'Electrodes', 'N1P gel pad on leaf 3; SRB2 clip on petiole; BIAS clip in soil', ...
       'Notes', 'ear clips dry', 'Duration', 600)
   ```

   A live plot opens, showing the signal low-passed at 5 Hz so mains doesn't hide slow
   changes (the saved data are unfiltered). Its title gives the mean and how much fast
   noise, mostly mains, was filtered out. Press a key in it to log an event (`t` touch,
   `w` water, `l` light on, `d` light off, space for anything else), ideally as the
   event starts. Press Esc or close the window to stop. Data are saved to disk every
   10 s, and the file is rewritten compactly when the recording ends. Default gain is
   8 (±562 mV). If the plot title says **RAILED**, lower it, e.g. `'Gain', 4`.

   To test without hardware: `record_brainflow('test', 'Synthetic', true, 'Duration', 30)`.

   If a recording crashes and the board won't reconnect, run
   `BoardShim.release_all_sessions()`.
4. Look at it:

   ```matlab
   quicklook          % latest recording
   ```
