% ANALYSE_WATERING  Did bottom-watering a dry golden pothos change its leaf potential?
%
% Recordings (2026-10-25), same electrodes throughout:
%   165245_pothos_bottom_water   30 min, before watering (laptop slept after 30 min)
%   174247_pothos_bottom_water   104 min: 36 min baseline, bottom watering
%                                (first "w" to last "e" marker), 67 min after
% Electrodes: N1P gel pad leaf A; SRB2 gel pad leaf B ~10 cm along the vine; BIAS gel
% pad leaf C. Gain 8. Soil dry > 1 week. (The 174247 metadata notes say "watering at
% ~50 min"; it was actually at ~36 min, as the markers show.)
%
% Steps
%   1. 1-s means of ch1 (also removes 50 Hz). Per-second mains and 5-40 Hz noise
%      (mains notched) as disturbance measures: mains jumps when someone is close.
%   2. Disturbed seconds are flagged and, for fluctuation measures, interpolated over.
%   3. Trend: a settling curve V = a + b*exp(-t/tau) is fitted to all pre-watering data
%      from both recordings on one clock; the departure from it is the effect estimate.
%      A linear trend over the last 20 min of baseline is the simpler alternative.
%   4. Local slope and fluctuation size (detrended, by timescale) in sliding 10-min
%      windows; windows containing the two large steps (15.5, 56.4 min) are excluded.
%
% Outputs: results/watering/fig1-4 (.png) and stats.txt.

config;
out_dir = fullfile(cfg.results, 'watering');
if ~isfolder(out_dir), mkdir(out_dir); end
fs = 250;
col.blue = [42 120 214]/255; col.orange = [235 104 52]/255; col.aqua = [27 175 122]/255;
col.grey = [.72 .72 .71];   col.ink2 = [82 81 78]/255;
log_file = fullfile(out_dir, 'stats.txt');
if isfile(log_file), delete(log_file); end
diary(log_file);

%% 1. Load and reduce to 1-s means
rec = load_recording(fullfile(cfg.raw, '2026-10-25', '174247_pothos_bottom_water.mat'));
x   = rec.data(:, 1);
N1  = floor(numel(x) / fs);
m1  = mean(reshape(x(1:N1*fs), fs, []), 1)';         % uV, 1 Hz
t1  = ((1:N1)' - 0.5) / 60;                           % minutes
w0  = rec.markers.t(1) / 60;   w1 = rec.markers.t(end) / 60;
fprintf('Watering recording: %.1f min, watering %.2f-%.2f min, %d dropped samples\n', ...
        N1/60, w0, w1, sum(max(mod(diff(rec.package_num), 256) - 1, 0)));

% disturbance measures
xn = x;
for f0 = [49.8 99.6]                                  % mains as seen by the board's clock
    [b, a] = iirnotch(f0/(fs/2), f0/(fs/2)/10);  xn = filtfilt(b, a, xn);
end
[b, a] = butter(4, [5 40]/(fs/2));   xb = filtfilt(b, a, xn);
[b, a] = butter(2, [48 52]/(fs/2));  xm = filtfilt(b, a, x);
rms1   = @(v) sqrt(mean(reshape(v(1:N1*fs).^2, fs, []), 1))';
r540   = rms1(xb);   rmains = rms1(xm);
clear x xn xb xm

%% 2. Disturbed seconds
dist = abs(rmains - movmedian(rmains, 301)) > 0.05 * movmedian(rmains, 301) | ...
       r540 > 2 * movmedian(r540, 301);
fprintf('Disturbed seconds: %.1f%%\n', 100 * mean(dist));
yc = m1;
yc(dist) = interp1(find(~dist), m1(~dist), find(dist), 'linear', 'extrap');

%% 3. Trend across both recordings
e   = load_recording(fullfile(cfg.raw, '2026-10-25', '165245_pothos_bottom_water.mat'));
ne  = floor((size(e.data, 1) - 1) / fs);              % last sample came after the sleep
me  = mean(reshape(e.data(1:ne*fs, 1), fs, []), 1)';
T0  = e.t_stamp(1);
te  = ((1:ne)' - 0.5) / 60;                           % minutes since 16:52:46
off = (rec.t_stamp(1) - T0) / 60;
tw  = off + t1;   W0 = off + w0;   W1 = off + w1;

% the +0.3 mV step at 15.47 min coincides with a disturbance: remove it for the trend
mc  = m1;
js  = find(abs(t1 - 15.47) < 0.02, 1);
jump = mean(m1(js+1:js+5)) - mean(m1(js-5:js-1));
mc(js:end) = mc(js:end) - jump;
fprintf('Step at 15.47 min (disturbance) removed: %.0f uV\n', jump);

k10 = @(v) mean(reshape(v(1:floor(numel(v)/10)*10), 10, []), 1)';
pre_w = tw < W0;
Tf  = [k10(te); k10(tw(pre_w))];   Vf = [k10(me); k10(mc(pre_w))] / 1000;
mdl = @(p, t) p(1) + p(2) * exp(-t / p(3));
p   = fminsearch(@(p) sum((Vf - mdl(p, Tf)).^2), [0 -5 30], ...
                 optimset('Display', 'off', 'MaxFunEvals', 1e4, 'MaxIter', 1e4));
res = mc/1000 - mdl(p, tw);                           % mV
kb  = pre_w & tw > tw(1) + 1;
kE  = tw > W1 + 3 & tw < W1 + 23;
fprintf('Settling fit: V = %.2f %+.2f exp(-t/%.1f min) mV\n', p);
fprintf('Departure from settling trend: baseline %.2f (SD of 1-min means %.2f) | 3-23 min after %.2f mV\n', ...
        mean(res(kb)), std(movmean(res(kb), 60)), mean(res(kE)));
[rmin, imin] = min(res(tw > W1));   tpost = tw(tw > W1);
fprintf('Largest departure %.2f mV at %.1f min after watering\n', rmin, tpost(imin) - W1);
kl  = tw > W0 - 20 & pre_w;   pl = polyfit(tw(kl), mc(kl)/1000, 1);
resl = mc/1000 - polyval(pl, tw);
fprintf('Linear-trend alternative: 3-23 min after %.2f mV (baseline SD of 1-min means %.2f)\n', ...
        mean(resl(kE)), std(movmean(resl(kl), 60)));

%% 4. Sliding 10-min windows: slope and fluctuation size
W = 600;   starts = 1:60:N1-W+1;   tc = (starts' + W/2) / 60;
bands = [0.002 0.01; 0.01 0.05; 0.05 0.5];   band_names = {'100-500 s', '20-100 s', '2-20 s'};
slope = nan(numel(starts), 1);   bp = nan(numel(starts), 3);
big_steps = [15.47 56.41];
for i = 1:numel(starts)
    seg = yc(starts(i):starts(i)+W-1);
    q = polyfit((1:W)', seg, 1);   slope(i) = q(1) * 60 / 1000;     % mV/min
    if any(big_steps > starts(i)/60 & big_steps < (starts(i)+W)/60), continue; end
    [pxx, f] = pwelch(detrend(seg), hann(300), 150, 600, 1);
    for k = 1:3, bp(i, k) = sqrt(bandpower(pxx, f, bands(k, :), 'psd')); end
end
sl_e = arrayfun(@(i) polyfit((1:W)', me(i:i+W-1), 1) * [60/1000; 0], 1:60:ne-W);
fprintf('10-min slopes, earlier recording: %+.3f to %+.3f mV/min\n', min(sl_e), max(sl_e));
fprintf('10-min slopes, baseline: %+.3f to %+.3f | after watering: min %+.3f mV/min\n', ...
        min(slope(tc < w0 - 5)), max(slope(tc < w0 - 5)), min(slope(tc > w1)));
neg = tc > w1 & slope < 0;
fprintf('Negative-slope windows after watering: centres %.1f-%.1f min\n', min(tc(neg)), max(tc(neg(1:find(tc > 60, 1)))));
grp = {tc > 5 & tc < w0 - 5, tc > w1 + 5 & tc < 70, tc >= 70};
for k = 1:3
    fprintf('Fluctuation %-9s baseline %5.1f | 42-70 min %5.1f | 70+ min %5.1f uV rms\n', band_names{k}, ...
            median(bp(grp{1}, k), 'omitnan'), median(bp(grp{2}, k), 'omitnan'), median(bp(grp{3}, k), 'omitnan'));
end
fprintf('Mains (disturbance-free median): baseline %.0f, after watering %.0f uV rms\n', ...
        median(rmains(~dist & t1 < w0)), median(rmains(~dist & t1 > w1 + 5)));
fprintf('5-40 Hz noise: baseline %.2f, after %.2f uV rms\n', ...
        median(r540(~dist & t1 < w0)), median(r540(~dist & t1 > w1 + 5)));
diary off

%% Figures
shade = @(ax, a, b) patch(ax, [a b b a], reshape(repmat(ylim(ax), 2, 1), 1, []), col.aqua, ...
                          'FaceAlpha', 0.25, 'EdgeColor', 'none', 'HandleVisibility', 'off');
tidy  = @(ax) set(ax, 'Box', 'off', 'XGrid', 'on', 'YGrid', 'on', 'GridColor', [.86 .86 .86], ...
                  'GridAlpha', 1, 'FontSize', 10, 'TickDir', 'out');

% Fig 1: overview
f1 = figure('Visible', 'off', 'Position', [40 40 1400 750], 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile; hold(ax, 'on');
plot(ax, t1, m1/1000, 'Color', col.grey, 'LineWidth', 0.5);
plot(ax, t1, movmean(m1, 30)/1000, 'Color', col.blue, 'LineWidth', 1.8);
shade(ax, w0, w1); tidy(ax); ylabel(ax, 'mV');
legend(ax, {'1-s averages', '30-s averages'}, 'Box', 'off', 'Location', 'northwest');
title(ax, 'Leaf potential, golden pothos (shaded: bottom watering)');
ax2 = nexttile; hold(ax2, 'on');
plot(ax2, t1, rmains, 'Color', col.ink2, 'LineWidth', 0.7);
shade(ax2, w0, w1); tidy(ax2); ylabel(ax2, '\muV rms'); xlabel(ax2, 'minutes');
title(ax2, 'Mains pickup per second: drops when someone is at the plant, steps up once the soil is wet');
linkaxes([ax ax2], 'x'); xlim(ax, [0 t1(end)]);
exportgraphics(f1, fullfile(out_dir, 'fig1_overview.png'), 'Resolution', 130);

% Fig 2: departure from the settling trend
f2 = figure('Visible', 'off', 'Position', [40 40 1400 800], 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile; hold(ax, 'on');
plot(ax, te, movmean(me, 10)/1000, 'Color', col.ink2, 'LineWidth', 1);
plot(ax, tw, movmean(mc, 10)/1000, 'Color', col.blue, 'LineWidth', 1);
tt = linspace(0, tw(end), 500);
plot(ax, tt, mdl(p, tt), '--', 'Color', col.orange, 'LineWidth', 2);
shade(ax, W0, W1); tidy(ax); ylabel(ax, 'mV');
legend(ax, {'earlier recording (before watering)', 'watering recording', ...
            'settling trend fitted to all pre-watering data'}, 'Box', 'off', 'Location', 'southeast');
title(ax, 'Both recordings on one clock (10-s averages)');
ax2 = nexttile; hold(ax2, 'on');
plot(ax2, tw, movmean(res, 30), 'Color', col.blue, 'LineWidth', 1.8);
yline(ax2, 0, 'Color', col.ink2);
shade(ax2, W0, W1); tidy(ax2); ylabel(ax2, 'mV');
xlabel(ax2, 'minutes since 16:52');
title(ax2, sprintf('Departure from the trend: %.1f mV below it 3-23 min after watering (baseline wobble %.2f mV)', ...
      mean(res(kE)), std(movmean(res(kb), 60))));
linkaxes([ax ax2], 'x'); xlim(ax, [0 tw(end)]);
exportgraphics(f2, fullfile(out_dir, 'fig2_trend_departure.png'), 'Resolution', 130);

% Fig 3: slope and fluctuation size over time
f3 = figure('Visible', 'off', 'Position', [40 40 1400 750], 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile; hold(ax, 'on');
plot(ax, tc, slope, 'Color', col.blue, 'LineWidth', 1.8); yline(ax, 0, 'Color', col.ink2);
shade(ax, w0, w1); tidy(ax); ylabel(ax, 'mV/min');
title(ax, 'Local slope (10-min windows, plotted at window centre): only negative after watering');
ax2 = nexttile; hold(ax2, 'on');
cl = {col.ink2, col.blue, col.orange};
for k = 1:3, plot(ax2, tc, bp(:, k), 'Color', cl{k}, 'LineWidth', 1.8); end
shade(ax2, w0, w1); tidy(ax2); ylabel(ax2, '\muV rms'); xlabel(ax2, 'minutes');
legend(ax2, strcat(band_names, ' fluctuations'), 'Box', 'off', 'Location', 'northwest');
title(ax2, 'Fluctuation size by timescale (trend removed; gaps = windows with a large step)');
linkaxes([ax ax2], 'x'); xlim(ax, [0 t1(end)]);
exportgraphics(f3, fullfile(out_dir, 'fig3_slope_fluctuations.png'), 'Resolution', 130);

% Fig 4: zoom around watering
f4 = figure('Visible', 'off', 'Position', [40 40 1400 700], 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
z = t1 > w0 - 10 & t1 < w1 + 25;
ax = nexttile; hold(ax, 'on');
plot(ax, t1(z), m1(z)/1000, 'Color', col.blue, 'LineWidth', 1);
shade(ax, w0, w1); tidy(ax); ylabel(ax, 'mV');
for i = 1:height(rec.markers), xline(ax, rec.markers.t(i)/60, ':', rec.markers.key(i), 'Color', col.ink2); end
title(ax, 'Watering close-up (1-s averages): no instant response; decline starts ~3 min later');
ax2 = nexttile; hold(ax2, 'on');
plot(ax2, t1(z), rmains(z), 'Color', col.ink2, 'LineWidth', 0.8);
shade(ax2, w0, w1); tidy(ax2); ylabel(ax2, '\muV rms'); xlabel(ax2, 'minutes');
title(ax2, 'Mains pickup: you at the plant (dip), then wet soil (higher level)');
linkaxes([ax ax2], 'x'); xlim(ax, [w0 - 10, w1 + 25]);
exportgraphics(f4, fullfile(out_dir, 'fig4_watering_zoom.png'), 'Resolution', 130);
close all
fprintf('Figures and stats saved to %s\n', out_dir);
