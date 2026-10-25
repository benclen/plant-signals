function stats = quicklook(file, channels)
% QUICKLOOK  First look at a recording: is the signal sensible?
%
%   quicklook()                     % most recent recording, cfg.plot_channels
%   quicklook(file)
%   quicklook(file, [1 2])
%
% One figure row per channel:
%   left    raw signal (mV) for the whole recording, with event markers
%   middle  slow component: downsampled to 10 Hz, offset removed
%   right   power spectrum (Welch), with mains and harmonics marked
% Prints a summary table (DC offset, drift, noise levels, mains, railing,
% timing gaps) and saves the figure to results/quicklook/.

config;
if nargin < 1 || isempty(file), file = 'latest'; end
rec = load_recording(file);
if nargin < 2, channels = cfg.plot_channels; end
channels = channels(channels <= size(rec.data, 2));

fs = double(rec.meta.fs_nominal);
[~, name] = fileparts(rec.file);
fprintf('\n%s\n  %s | %s\n  electrodes: %s\n  notes: %s\n', name, ...
        rec.meta.plant, rec.meta.label, rec.meta.electrodes, rec.meta.notes);

% Dropped samples (e.g. radio loss). BrainFlow recordings have the Cyton's
% sample counter (0-255); for LSL recordings, look for gaps in the timestamps.
if isfield(rec, 'package_num') && numel(rec.package_num) > 1
    step = mod(diff(rec.package_num), 256);
    fprintf('  %.1f min, %d samples dropped (from the sample counter)\n', ...
            rec.t(end)/60, sum(step(step > 1) - 1));
else
    dt = diff(rec.t);
    fprintf('  %.1f min, measured fs %.2f Hz, %d timing gaps (longest %.2f s)\n', ...
            rec.t(end)/60, (numel(rec.t) - 1) / rec.t(end), sum(dt > 1.5 / fs), max([dt; 0]));
end

fig = figure('Name', name, 'NumberTitle', 'off', 'Position', [100 100 1400 300*numel(channels)]);
rows = cell(numel(channels), 1);
for k = 1:numel(channels)
    ch = channels(k);
    x  = rec.data(:, ch);

    % Slow component: 250 Hz -> 10 Hz with an anti-alias filter.
    fs_slow = 10;
    x_slow  = resample(x - mean(x), fs_slow, fs);
    t_slow  = (0:numel(x_slow)-1)' / fs_slow;

    % Spectrum, with ~100 s windows so we can see down to ~0.01 Hz.
    win = min(numel(x), round(100 * fs));
    [pxx, f] = pwelch(x - mean(x), hann(win), round(win/2), [], fs);

    % Summary numbers
    p_drift = polyfit(rec.t / 60, x / 1000, 1);   % mV per minute
    r.channel      = ch;
    r.offset_mV    = mean(x) / 1000;
    r.drift_mV_min = p_drift(1);
    r.slow_SD_uV   = std(detrend(x_slow));                   % < ~5 Hz, trend removed
    r.fast_SD_uV   = std(highpass_simple(x, fs, 1));         % > 1 Hz
    % Mains: biggest peak within 3 Hz of cfg.mains_hz. It can sit slightly off
    % 50 Hz because the board's clock isn't exactly 250 Hz.
    near = find(abs(f - cfg.mains_hz) <= 3);
    [~, i_pk] = max(pxx(near));
    r.mains_hz     = f(near(i_pk));
    r.mains_uV     = sqrt(bandpower(pxx, f, r.mains_hz + [-1 1], 'psd'));
    r.railed_pct   = 100 * mean(abs(x) > 0.95 * rec.meta.rail_uv);
    rows{k} = struct2table(r);

    % Raw
    subplot(numel(channels), 3, 3*k-2);
    plot(rec.t, x / 1000, 'k');
    add_markers(rec.markers);
    xlabel('time (s)'); ylabel(sprintf('ch%d (mV)', ch)); grid on;
    title(sprintf('raw, offset %.1f mV', r.offset_mV));

    % Slow
    subplot(numel(channels), 3, 3*k-1);
    plot(t_slow, x_slow, 'k');
    add_markers(rec.markers);
    xlabel('time (s)'); ylabel('\muV'); grid on;
    title('slow component (10 Hz, offset removed)');

    % Spectrum
    subplot(numel(channels), 3, 3*k);
    loglog(f(2:end), pxx(2:end), 'k'); hold on;
    for h = r.mains_hz * (1:floor(fs/2/r.mains_hz))
        xline(h, ':r');
    end
    xlabel('frequency (Hz)'); ylabel('\muV^2/Hz'); grid on;
    title(sprintf('spectrum, mains %.1f \\muV rms at %.2f Hz', r.mains_uV, r.mains_hz));
    xlim([f(2) fs/2]);
end
sgtitle(strrep(name, '_', '\_'));

stats = vertcat(rows{:});
disp(stats);

out_dir = fullfile(cfg.results, 'quicklook');
if ~isfolder(out_dir), mkdir(out_dir); end
exportgraphics(fig, fullfile(out_dir, [name '.png']), 'Resolution', 150);
end

function add_markers(markers)
for i = 1:height(markers)
    xline(markers.t(i), '-b', markers.key(i), 'LabelOrientation', 'horizontal');
end
end

function y = highpass_simple(x, fs, fc)
% 2nd-order Butterworth high-pass, zero phase. Used only for a noise number.
[b, a] = butter(2, fc / (fs/2), 'high');
y = filtfilt(b, a, x - mean(x));
end
