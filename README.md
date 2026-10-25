# plant-signals

Recording electrical signals from houseplants with an OpenBCI Cyton board, as a basis
for sonifying them later (Ableton). First plant: a golden pothos.

Current pipeline: **Cyton → OpenBCI GUI → LSL → MATLAB**. Later we may drop the GUI and
read the board directly with BrainFlow.

## Contents

```
code/
  config.m              every path and parameter, in one struct `cfg`
  acquisition/
    record_lsl.m        records the GUI's LSL stream to data/raw, with a live plot
  analysis/
    quicklook.m         first look at a recording: raw, slow component, spectrum, summary
  helpers/
    load_recording.m    loads a recording (or the latest one)
    external/           third-party code (liblsl-Matlab goes here)
data/
  raw/<yyyy-mm-dd>/     one .mat per recording: <HHMMSS>_<label>.mat
  recording_log.csv     one line per recording (settings, duration, notes)
results/                everything the analysis code produces
figures/                figure scripts, output/ for the figures
notes/                  dated session notes
PLAN.md                 aims, decisions, status
```

## Requirements

- MATLAB R2024a with the Signal Processing Toolbox.
- [liblsl-Matlab](https://github.com/labstreaminglayer/liblsl-Matlab/releases): unzip
  the Windows release into `code/helpers/external/liblsl-Matlab` (or set
  `cfg.lsl_path` in `config.m`).
- OpenBCI GUI.

## Recording

1. Plug in the Cyton dongle, start the OpenBCI GUI, start the data stream.
2. In the GUI's **Networking** widget: protocol **LSL**, data type **TimeSeriesRaw**
   (not TimeSeriesFilt: the GUI's filters would remove the slow signals we are after).
   Start the stream.
3. In MATLAB:

   ```matlab
   cd code
   record_lsl('pothos_ch1_gel', 'Plant', 'golden pothos', ...
              'Electrodes', 'N1P gel pad on leaf 3; SRB clip on petiole; BIAS clip in soil', ...
              'Notes', 'ear clips dry', 'Duration', 600)
   ```

   A live plot opens. Press a key in it to log an event (`t` touch, `w` water,
   `l` light on, `d` light off, space for anything else). Esc or closing the window
   stops; data are saved to disk every 10 s anyway.
4. Look at it:

   ```matlab
   quicklook          % latest recording
   ```
