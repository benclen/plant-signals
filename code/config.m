% CONFIG  Every path and parameter for the project, in one struct `cfg`.
%
% Run this first (scripts call it themselves). Edit values here rather than
% inside individual scripts.

cfg = struct();

%% Paths
cfg.root     = fileparts(fileparts(mfilename('fullpath')));   % project root
cfg.code     = fullfile(cfg.root, 'code');
cfg.raw      = fullfile(cfg.root, 'data', 'raw');             % one folder per day
cfg.log_file = fullfile(cfg.root, 'data', 'recording_log.csv');
cfg.results  = fullfile(cfg.root, 'results');
cfg.figures  = fullfile(cfg.root, 'figures', 'output');

% BrainFlow MATLAB binding (main recording route, record_brainflow.m).
% EDIT THIS to wherever the binding lives on your machine.
cfg.brainflow_path = fullfile(getenv('USERPROFILE'), ...
    'OneDrive - King''s College London', 'Documents', 'MATLAB', 'AddOns', 'brainflow');

% liblsl-Matlab (fallback route via the OpenBCI GUI, record_lsl.m; optional).
% https://github.com/labstreaminglayer/liblsl-Matlab, Win_amd64_R2020b build.
cfg.lsl_path = fullfile(cfg.code, 'helpers', 'external', 'liblsl-Matlab');

addpath(fullfile(cfg.code, 'acquisition'), ...
        fullfile(cfg.code, 'analysis'), ...
        fullfile(cfg.code, 'helpers'));
if isfolder(cfg.brainflow_path)
    % root (classes), lib (DLLs) and inc (headers) only: examples/ has
    % generically named scripts we don't want on the path
    addpath(cfg.brainflow_path, fullfile(cfg.brainflow_path, 'lib'), ...
            fullfile(cfg.brainflow_path, 'inc'));
end
if isfolder(cfg.lsl_path)
    addpath(genpath(cfg.lsl_path));
end

%% Board (BrainFlow)
% Close the OpenBCI GUI's session first: only one program can use the port.
cfg.board.serial_port = 'COM5';     % Cyton dongle (Device Manager > Ports)
cfg.board.gain        = 8;          % 1, 2, 4, 6, 8, 12 or 24 (range +/- 4.5 V / gain:
                                    % 8 -> +/- 562 mV). Electrode offsets reached
                                    % ~140 mV in the tissue test, too close to 24's limit
cfg.board.channels    = 1;          % channels in use; the rest are powered down
cfg.board.srb2        = true;       % true: channels referenced to SRB2 (bottom SRB pin)
cfg.board.bias        = true;       % true: channels in use feed the bias drive

%% LSL stream (fallback route)
% In the OpenBCI GUI Networking widget choose LSL, data type "TimeSeriesRaw"
% (not "TimeSeriesFilt": we want the unfiltered, DC-coupled signal, because
% plant potentials are very slow).
cfg.lsl_stream_type = 'EEG';        % the GUI's default "type" field
cfg.lsl_stream_name = '';           % '' = take the first stream of that type
cfg.lsl_timeout_s   = 10;           % how long to look for the stream

%% Hardware (recorded with each file, for reference)
cfg.fs_nominal  = 250;              % Cyton sample rate (Hz)
cfg.n_channels  = 8;

%% Recording
cfg.flush_every_s   = 10;           % write buffered data to disk this often
cfg.plot_window_s   = 60;           % seconds shown in the live plot
cfg.plot_channels   = cfg.board.channels;   % which channels to show live
cfg.plot_lowpass_hz = 5;            % live plot shows the signal low-passed at this
                                    % (removes mains); the saved data are untouched

%% Quick-look analysis
cfg.mains_hz      = 50;             % UK mains
