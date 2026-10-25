function rec = load_recording(file)
% LOAD_RECORDING  Load a recording saved by record_lsl.
%
%   rec = load_recording(file)
%   rec = load_recording()        % the most recent recording
%   rec = load_recording('latest')
%
% rec has fields data (samples x channels, uV), t_lsl, t (seconds from the
% first sample), markers (with an added t column, seconds from the first
% sample), meta and file.

if nargin < 1 || strcmp(file, 'latest')
    file = latest_recording();
end
s = load(file);
rec = s;
rec.file = file;
if isempty(s.t_lsl)
    t0 = 0;
else
    t0 = s.t_lsl(1);
end
rec.t = s.t_lsl - t0;
rec.markers.t = rec.markers.t_lsl - t0;
end

function file = latest_recording()
config;
files = dir(fullfile(cfg.raw, '*', '*.mat'));
if isempty(files)
    error('No recordings in %s yet.', cfg.raw);
end
[~, i] = max([files.datenum]);
file = fullfile(files(i).folder, files(i).name);
end
