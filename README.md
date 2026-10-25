# plant-signals

Recording electrical signals from houseplants with an OpenBCI Cyton board, as a basis
for sonifying them later (Ableton). First plant: a golden pothos.

Main pipeline: **Cyton → BrainFlow → MATLAB**. The OpenBCI GUI is used only to set up
and check electrodes. A fallback route through the GUI's LSL stream is kept
(`record_lsl.m`).

## Contents

```
code/
  config.m                every path and parameter, in one struct `cfg`
  acquisition/
    record_brainflow.m    records from the Cyton via BrainFlow, with a live plot (main)
    record_lsl.m          records the OpenBCI GUI's LSL stream instead (fallback)
  analysis/
    quicklook.m           first look at a recording: raw, slow component, spectrum, summary
  helpers/
    load_recording.m      loads a recording (or the latest one)
    append_recording_log.m
    external/             third-party code (liblsl-Matlab, if used)
data/
  raw/<yyyy-mm-dd>/       one .mat per recording: <HHMMSS>_<label>.mat
  recording_log.csv       one line per recording (settings, duration, notes)
results/                  everything the analysis code produces
figures/                  figure scripts, output/ for the figures
notes/                    dated session notes
PLAN.md                   aims, decisions, status
```

## Requirements

- MATLAB R2024a with the Signal Processing Toolbox.
- BrainFlow MATLAB binding (installed in MATLAB AddOns; path in `cfg.brainflow_path`).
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
   10 s, and the file is rewritten compactly when the recording ends. Default gain is 8 (±562 mV). If the plot title says **RAILED**, lower it,
   e.g. `'Gain', 4`.

   To test without hardware: `record_brainflow('test', 'Synthetic', true, 'Duration', 30)`.

   If a recording crashes and the board won't reconnect, run
   `BoardShim.release_all_sessions()`.
4. Look at it:

   ```matlab
   quicklook          % latest recording
   ```
