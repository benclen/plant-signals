function rec = load_recording(file)
% LOAD_RECORDING  Load a recording saved by record_brainflow or record_lsl.
%
%   rec = load_recording(file)
%   rec = load_recording()        % the most recent recording
%   rec = load_recording('latest')
%
% rec has fields data (samples x channels, uV), t_stamp, t (seconds from the
% first sample), markers (with an added t column, seconds from the first
% sample), meta and file.

if nargin < 1 || strcmp(file, 'latest')
    file = latest_recording();
end
s = load(file);
rec = s;
rec.file = file;
if isfield(s.meta, 'source') && strcmp(s.meta.source, 'brainflow')
    % BrainFlow stamps samples in bursts as they arrive, so its timestamps
    % jitter (and can even step backwards). The Cyton's own clock is steady,
    % so time = sample number / fs. Markers go to the first sample stamped at
    % or after the key press.
    fs = double(s.meta.fs_nominal);
    rec.t = (0:numel(s.t_stamp)-1)' / fs;
    rec.markers.t = nan(height(rec.markers), 1);
    for i = 1:height(rec.markers)
        k = find(s.t_stamp >= rec.markers.t_stamp(i), 1);
        if isempty(k), k = numel(rec.t); end
        rec.markers.t(i) = rec.t(k);
    end
else
    if isempty(s.t_stamp)
        t0 = 0;
    else
        t0 = s.t_stamp(1);
    end
    rec.t = s.t_stamp - t0;
    rec.markers.t = rec.markers.t_stamp - t0;
end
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
