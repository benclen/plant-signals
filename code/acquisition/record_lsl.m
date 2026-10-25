function file = record_lsl(label, varargin)
% RECORD_LSL  Record the OpenBCI GUI's LSL stream to a .mat file, with a live plot.
%
%   file = record_lsl(label)
%   file = record_lsl(label, 'Name', value, ...)
%
% Start the OpenBCI GUI, start its data stream, and in the Networking widget
% start an LSL stream of type TimeSeriesRaw. Then run, e.g.:
%
%   record_lsl('pothos_ch1_gel', 'Plant', 'golden pothos', ...
%              'Electrodes', 'N1P gel pad on leaf 3; SRB clip on petiole; BIAS clip in soil', ...
%              'Notes', 'first try, ear clips dry', 'Duration', 600)
%
% While recording:
%   - press any key in the plot window to log an event marker with that key
%     (suggested: t = touch, w = water, l = light on, d = light off, space = other)
%   - press Esc, or close the window, to stop. Avoid Ctrl+C: data are written
%     to disk every 10 s so little is lost, but the end-of-recording summary
%     and the log line are skipped (quicklook still works on the file).
%
% Options:
%   'Plant'       free text, e.g. 'golden pothos'
%   'Electrodes'  free text describing where each electrode is
%   'Gain'        Cyton channel gain set in the GUI (default 24), used for the
%                 "railed" warning and stored in the file
%   'Notes'       free text
%   'Duration'    seconds to record (default Inf = until stopped)
%
% Output: data/raw/<yyyy-mm-dd>/<HHMMSS>_<label>.mat, containing
%   data     samples x channels, microvolts (as sent by the GUI)
%   t_stamp  LSL timestamp of each sample (sender clock)
%   markers  table of key-press events: t_stamp, key
%   meta     struct of settings, stream info and the options above
% and one line appended to data/recording_log.csv. Load it with load_recording.

p = inputParser;
p.addRequired('label', @(s) ischar(s) || isstring(s));
p.addParameter('Plant', '');
p.addParameter('Electrodes', '');
p.addParameter('Gain', 24);
p.addParameter('Notes', '');
p.addParameter('Duration', Inf);
p.parse(label, varargin{:});
opt = p.Results;

cfg = struct();   % declared here so the config script can fill it (nested functions need this)
config;

%% Find the stream
if ~exist('lsl_loadlib', 'file')
    error(['liblsl-Matlab not found. Put it in %s, or set cfg.lsl_path in ' ...
           'config.m.'], cfg.lsl_path);
end
lib = lsl_loadlib();
fprintf('Looking for an LSL stream of type "%s"...\n', cfg.lsl_stream_type);
if isempty(cfg.lsl_stream_name)
    streams = lsl_resolve_byprop(lib, 'type', cfg.lsl_stream_type, 1, cfg.lsl_timeout_s);
else
    streams = lsl_resolve_byprop(lib, 'name', cfg.lsl_stream_name, 1, cfg.lsl_timeout_s);
end
if isempty(streams)
    error('No LSL stream found. Is the GUI streaming, with LSL started in the Networking widget?');
end
inlet = lsl_inlet(streams{1});
info  = inlet.info();
fs    = info.nominal_srate();
n_ch  = info.channel_count();
fprintf('Connected to "%s": %d channels at %g Hz.\n', info.name(), n_ch, fs);

%% Set up the output file
start_time = datetime('now');
day_dir = fullfile(cfg.raw, char(start_time, 'yyyy-MM-dd'));
if ~isfolder(day_dir), mkdir(day_dir); end
file = fullfile(day_dir, sprintf('%s_%s.mat', char(start_time, 'HHmmss'), char(opt.label)));

meta = struct();
meta.label        = char(opt.label);
meta.plant        = opt.Plant;
meta.electrodes   = opt.Electrodes;
meta.gain         = opt.Gain;
meta.notes        = opt.Notes;
meta.start_time   = char(start_time, 'yyyy-MM-dd HH:mm:ss');
meta.source       = 'lsl';
meta.stream_name  = info.name();
meta.stream_type  = info.type();
meta.fs_nominal   = fs;
meta.n_channels   = n_ch;
meta.rail_uv      = 4.5 / opt.Gain * 1e6;   % ADS1299 input range is +/- Vref/gain, Vref = 4.5 V
meta.time_correction_s = NaN;                       % filled in at the end

data    = zeros(0, n_ch);          % created empty in the file, then grown
t_stamp   = zeros(0, 1);
markers = table(zeros(0,1), strings(0,1), 'VariableNames', {'t_stamp', 'key'});
save(file, 'data', 't_stamp', 'markers', 'meta', '-v7.3');
mf = matfile(file, 'Writable', true);
n_saved = 0;
n_markers_saved = 0;   % markers table is only re-saved when it changes (re-saving
                       % an object in a v7.3 file leaves dead space each time)

%% Buffers
buf_x = zeros(0, n_ch);    % not yet written to disk
buf_t = zeros(0, 1);
n_plot = round(cfg.plot_window_s * fs);
plot_x = nan(n_plot, n_ch);   % rolling window for the live plot: raw
plot_s = nan(n_plot, n_ch);   %   and low-passed
plot_t = nan(n_plot, 1);
last_t = NaN;
lp = live_lowpass(cfg.plot_lowpass_hz, fs);

%% Live plot
stop_now = false;
fig = figure('Name', sprintf('Recording: %s  (Esc to stop, any key = marker)', meta.label), ...
             'NumberTitle', 'off', 'KeyPressFcn', @on_key, ...
             'CloseRequestFcn', @(~,~) request_stop());
chans = cfg.plot_channels(cfg.plot_channels <= n_ch);
ax = gobjects(numel(chans), 1);
ln = gobjects(numel(chans), 1);
for c = 1:numel(chans)
    ax(c) = subplot(numel(chans), 1, c);
    ln(c) = plot(ax(c), nan, nan, 'k');
    ylabel(ax(c), sprintf('ch%d (mV)', chans(c)));
    grid(ax(c), 'on');
end
xlabel(ax(end), 'time (s)');

%% Record
fprintf('Recording to %s\n', file);
t0 = tic;
last_flush = tic;
try
while ~stop_now && toc(t0) < opt.Duration
    [x, ts] = inlet.pull_chunk();   % x is channels x samples
    if ~isempty(ts)
        x = double(x');  ts = ts(:);
        buf_x = [buf_x; x];   buf_t = [buf_t; ts];   %#ok<AGROW>
        [xs, lp] = live_lowpass(lp, x);
        n_new = numel(ts);
        if n_new >= n_plot
            plot_x = x(end-n_plot+1:end, :);   plot_s = xs(end-n_plot+1:end, :);
            plot_t = ts(end-n_plot+1:end);
        else
            plot_x = [plot_x(n_new+1:end, :); x];   plot_s = [plot_s(n_new+1:end, :); xs];
            plot_t = [plot_t(n_new+1:end); ts];
        end
        last_t = ts(end);
    end

    if toc(last_flush) >= cfg.flush_every_s
        flush();
        last_flush = tic;
    end
    update_plot();
    pause(0.1);
end
catch err
    finish();       % save what we have, then report the error
    rethrow(err);
end
finish();

%% Nested functions
    function on_key(~, evt)
        if strcmp(evt.Key, 'escape')
            request_stop();
            return
        end
        key = string(evt.Character);
        if key == "" || key == " ", key = string(evt.Key); end
        markers = [markers; {last_t, key}];
        fprintf('  marker "%s" at %.1f s\n', key, toc(t0));
    end

    function request_stop()
        stop_now = true;
    end

    function flush()
        n_new = numel(buf_t);
        if n_new > 0
            mf.data(n_saved+1:n_saved+n_new, 1:n_ch) = buf_x;
            mf.t_stamp(n_saved+1:n_saved+n_new, 1)     = buf_t;
            n_saved = n_saved + n_new;
            buf_x = zeros(0, n_ch);  buf_t = zeros(0, 1);
        end
        if height(markers) > n_markers_saved
            mf.markers = markers;
            n_markers_saved = height(markers);
        end
    end

    function update_plot()
        first = find(~isnan(plot_t), 1);
        if ~isvalid(fig) || isempty(first), return; end
        tt = plot_t - plot_t(first);
        last_s = (n_plot - round(fs) + 1) : n_plot;   % last second
        for j = 1:numel(chans)
            set(ln(j), 'XData', tt, 'YData', plot_s(:, chans(j)) / 1000);
            recent = plot_x(last_s, chans(j));
            fast   = recent - plot_s(last_s, chans(j));   % what the low-pass removed
            msg = sprintf('ch%d  (< %g Hz)   mean %.2f mV   fast noise %.1f uV rms (mostly mains)', ...
                          chans(j), cfg.plot_lowpass_hz, mean(recent, 'omitnan')/1000, ...
                          sqrt(mean(fast.^2, 'omitnan')));
            if any(abs(recent) > 0.95 * meta.rail_uv)
                msg = [msg '   ** RAILED: lower the gain **']; %#ok<AGROW>
                title(ax(j), msg, 'Color', 'r');
            else
                title(ax(j), msg, 'Color', 'k');
            end
        end
        drawnow limitrate;
    end

    function finish()
        flush();
        try
            meta.time_correction_s = inlet.time_correction();
        catch
        end
        meta.duration_s  = n_saved / fs;
        meta.n_samples   = n_saved;
        if n_saved > 1
            tt = mf.t_stamp;
            meta.fs_measured = (n_saved - 1) / (tt(end) - tt(1));
        else
            meta.fs_measured = NaN;
        end
        mf.meta = meta;
        try
            compact_recording(file);   % the file grew in 10-s pieces; rewrite it compactly
        catch err_c
            warning("Could not compact %s (data are safe, just large): %s", file, err_c.message);
        end
        append_recording_log(cfg.log_file, file, meta, height(markers));
        if isvalid(fig), delete(fig); end
        fprintf('Saved %.1f s (%d samples, %d markers, measured fs %.2f Hz) to\n  %s\n', ...
                meta.duration_s, n_saved, height(markers), meta.fs_measured, file);
    end
end

