function file = record_brainflow(label, varargin)
% RECORD_BRAINFLOW  Record from the Cyton with BrainFlow, with a live plot.
%
%   file = record_brainflow(label)
%   file = record_brainflow(label, 'Name', value, ...)
%
% Set up and check the electrodes in the OpenBCI GUI if you like, then STOP
% the GUI's session (only one program can use the dongle's port). Then e.g.:
%
%   record_brainflow('pothos_ch1_gel', 'Plant', 'golden pothos', ...
%       'Electrodes', 'N1P gel pad on leaf 3; SRB2 clip on petiole; BIAS clip in soil', ...
%       'Notes', 'ear clips dry', 'Duration', 600)
%
%   record_brainflow('test', 'Synthetic', true, 'Duration', 30)   % no hardware
%
% While recording:
%   - press any key in the plot window to log an event marker with that key
%     (suggested: t = touch, w = water, l = light on, d = light off, space = other)
%   - press Esc, or close the window, to stop. Avoid Ctrl+C: data are written
%     to disk every 10 s so little is lost, but the board session is left
%     open (run BoardShim.release_all_sessions() to free it) and the log line
%     is skipped.
%
% Options (defaults from config.m, cfg.board):
%   'Plant', 'Electrodes', 'Notes'   free text, stored with the recording
%   'Duration'    seconds to record (default Inf = until stopped)
%   'Gain'        1, 2, 4, 6, 8, 12 or 24
%   'Channels'    channels in use (the others are powered down)
%   'SerialPort'  e.g. 'COM5'
%   'Synthetic'   true = BrainFlow's synthetic board, for testing without hardware
%
% Output: data/raw/<yyyy-mm-dd>/<HHMMSS>_<label>.mat, containing
%   data         samples x 8 channels, microvolts
%   t_stamp      timestamp of each sample (Unix time, s)
%   package_num  Cyton sample counter (0-255); jumps mean dropped samples
%   markers      table of key-press events: t_stamp, key
%   meta         struct of settings and the options above
% and one line appended to data/recording_log.csv. Load it with load_recording.

cfg = struct();   % declared here so the config script can fill it (nested functions need this)
config;

p = inputParser;
p.addRequired('label', @(s) ischar(s) || isstring(s));
p.addParameter('Plant', '');
p.addParameter('Electrodes', '');
p.addParameter('Notes', '');
p.addParameter('Duration', Inf);
p.addParameter('Gain', cfg.board.gain);
p.addParameter('Channels', cfg.board.channels);
p.addParameter('SerialPort', cfg.board.serial_port);
p.addParameter('Synthetic', false);
p.parse(label, varargin{:});
opt = p.Results;

gain_codes = containers.Map({1, 2, 4, 6, 8, 12, 24}, {0, 1, 2, 3, 4, 5, 6});
if ~isKey(gain_codes, opt.Gain)
    error('Gain must be 1, 2, 4, 6, 8, 12 or 24.');
end

%% Connect
if ~exist('BoardShim', 'class')
    error('BrainFlow not found. Check cfg.brainflow_path in config.m.');
end
params = BrainFlowInputParams();
if opt.Synthetic
    board_id = int32(BoardIds.SYNTHETIC_BOARD);
else
    board_id = int32(BoardIds.CYTON_BOARD);
    params.serial_port = char(opt.SerialPort);
end
preset = int32(BrainFlowPresets.DEFAULT_PRESET);
board = BoardShim(board_id, params);
try
    board.prepare_session();
catch err
    error(['Could not connect on %s (%s).\nIs the dongle plugged in, the board on, ' ...
           'and the OpenBCI GUI session stopped? If a previous recording crashed, ' ...
           'run BoardShim.release_all_sessions().'], opt.SerialPort, err.message);
end

fs       = double(BoardShim.get_sampling_rate(board_id, preset));   % BrainFlow returns int32
exg_rows = BoardShim.get_exg_channels(board_id, preset);
exg_rows = exg_rows(1:min(8, end));                  % synthetic board has 16
ts_row   = BoardShim.get_timestamp_channel(board_id, preset);
pkg_row  = BoardShim.get_package_num_channel(board_id, preset);
n_ch     = numel(exg_rows);

%% Channel settings
% Cyton command per channel: x <ch> <power down> <gain> <input type> <bias> <SRB2> <SRB1> X
% BrainFlow reads these commands and scales the data to microvolts for the new gain.
commands = strings(n_ch, 1);
if ~opt.Synthetic
    g = gain_codes(opt.Gain);
    for ch = 1:n_ch
        if ismember(ch, opt.Channels)
            commands(ch) = sprintf('x%d0%d0%d%d0X', ch, g, cfg.board.bias, cfg.board.srb2);
        else
            commands(ch) = sprintf('x%d1%d0000X', ch, g);   % powered down
        end
        board.config_board(char(commands(ch)));
    end
end

%% Output file
start_time = datetime('now');
day_dir = fullfile(cfg.raw, char(start_time, 'yyyy-MM-dd'));
if ~isfolder(day_dir), mkdir(day_dir); end
file = fullfile(day_dir, sprintf('%s_%s.mat', char(start_time, 'HHmmss'), char(opt.label)));

meta = struct();
meta.label        = char(opt.label);
meta.plant        = opt.Plant;
meta.electrodes   = opt.Electrodes;
meta.notes        = opt.Notes;
meta.start_time   = char(start_time, 'yyyy-MM-dd HH:mm:ss');
meta.source       = 'brainflow';
meta.board        = char(BoardShim.get_device_name(board_id, preset));
meta.synthetic    = opt.Synthetic;
meta.serial_port  = char(opt.SerialPort);
meta.gain         = opt.Gain;
meta.channels     = opt.Channels;
meta.srb2         = cfg.board.srb2;
meta.bias         = cfg.board.bias;
meta.commands     = commands;
meta.brainflow_version = char(BoardShim.get_version());
meta.fs_nominal   = fs;
meta.n_channels   = n_ch;
meta.rail_uv      = 4.5 / opt.Gain * 1e6;   % ADS1299 input range is +/- Vref/gain, Vref = 4.5 V

data        = zeros(0, n_ch);          % created empty in the file, then grown
t_stamp     = zeros(0, 1);
package_num = zeros(0, 1);
markers = table(zeros(0,1), strings(0,1), 'VariableNames', {'t_stamp', 'key'});
save(file, 'data', 't_stamp', 'package_num', 'markers', 'meta', '-v7.3');
mf = matfile(file, 'Writable', true);
n_saved = 0;
n_markers_saved = 0;   % markers table is only re-saved when it changes (re-saving
                       % an object in a v7.3 file leaves dead space each time)

%% Buffers
buf = zeros(0, n_ch + 2);            % [data, t_stamp, package_num], not yet on disk
n_plot = round(cfg.plot_window_s * fs);
plot_x = nan(n_plot, n_ch);          % rolling window for the live plot: raw
plot_s = nan(n_plot, n_ch);          %   and low-passed
plot_t = nan(n_plot, 1);
last_t = NaN;
lp = live_lowpass(cfg.plot_lowpass_hz, fs);

%% Live plot
stop_now = false;
fig = figure('Name', sprintf('Recording: %s  (Esc to stop, any key = marker)', meta.label), ...
             'NumberTitle', 'off', 'KeyPressFcn', @on_key, ...
             'CloseRequestFcn', @(~,~) request_stop());
chans = opt.Channels(opt.Channels <= n_ch);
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
board.start_stream(45000, '');
fprintf('Recording %s at %g Hz, gain %d, to %s\n', meta.board, fs, opt.Gain, file);
t0 = tic;
last_flush = tic;
try
while ~stop_now && toc(t0) < opt.Duration
    n_avail = board.get_board_data_count(preset);
    if n_avail > 0
        raw = board.get_board_data(n_avail, preset);   % rows x samples
        x  = raw(exg_rows, :)';
        ts = raw(ts_row, :)';
        buf = [buf; x, ts, raw(pkg_row, :)'];   %#ok<AGROW>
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
    finish();       % save what we have and free the board, then report the error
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
        n_new = size(buf, 1);
        if n_new > 0
            rows = n_saved+1 : n_saved+n_new;
            mf.data(rows, 1:n_ch)     = buf(:, 1:n_ch);
            mf.t_stamp(rows, 1)       = buf(:, n_ch+1);
            mf.package_num(rows, 1)   = buf(:, n_ch+2);
            n_saved = n_saved + n_new;
            buf = zeros(0, n_ch + 2);
        end
        if height(markers) > n_markers_saved
            mf.markers = markers;
            n_markers_saved = height(markers);
        end
    end

    function update_plot()
        first = find(~isnan(plot_t), 1);
        if ~isvalid(fig) || isempty(first), return; end
        % sample-count time axis: BrainFlow's timestamps jitter
        tt = ((1:n_plot)' - first) / fs;
        last_s = (n_plot - round(fs) + 1) : n_plot;   % last second
        for j = 1:numel(chans)
            set(ln(j), 'XData', tt, 'YData', plot_s(:, chans(j)) / 1000);
            recent = plot_x(last_s, chans(j));
            fast   = recent - plot_s(last_s, chans(j));   % what the low-pass removed
            msg = sprintf('ch%d  (< %g Hz)   mean %.2f mV   fast noise %.1f uV rms (mostly mains)', ...
                          chans(j), cfg.plot_lowpass_hz, mean(recent, 'omitnan')/1000, ...
                          sqrt(mean(fast.^2, 'omitnan')));
            if any(abs(recent) > 0.95 * meta.rail_uv)
                title(ax(j), [msg '   ** RAILED: lower the gain **'], 'Color', 'r');
            else
                title(ax(j), msg, 'Color', 'k');
            end
        end
        drawnow limitrate;
    end

    function finish()
        try board.stop_stream(); catch, end
        % pick up anything that arrived since the last pull
        try
            n_avail = board.get_board_data_count(preset);
            if n_avail > 0
                raw = board.get_board_data(n_avail, preset);
                buf = [buf; raw(exg_rows, :)', raw(ts_row, :)', raw(pkg_row, :)'];
            end
        catch
        end
        try board.release_session(); catch, end
        flush();
        meta.duration_s = n_saved / fs;
        meta.n_samples  = n_saved;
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
