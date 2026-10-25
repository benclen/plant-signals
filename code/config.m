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

% liblsl-Matlab (https://github.com/labstreaminglayer/liblsl-Matlab).
% Unzip the release into code/helpers/external/liblsl-Matlab, or point this
% at wherever you already have it.
cfg.lsl_path = fullfile(cfg.code, 'helpers', 'external', 'liblsl-Matlab');

addpath(fullfile(cfg.code, 'acquisition'), ...
        fullfile(cfg.code, 'analysis'), ...
        fullfile(cfg.code, 'helpers'));
if isfolder(cfg.lsl_path)
    addpath(genpath(cfg.lsl_path));
end

%% LSL stream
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
cfg.plot_channels   = 1;            % which channels to show live

%% Quick-look analysis
cfg.mains_hz      = 50;             % UK mains
