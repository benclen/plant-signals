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
%   4. Local slope in sliding 10-min windows, both recordings.
%   5. Fluctuation size by timescale (2-20, 20-100, 100-500 s), both recordings, with
%      the two large steps (15.5, 56.4 min) subtracted. Compared with the growth
%      projected from before watering.
%
% Outputs: results/watering/fig1-5 (.png) and stats.txt.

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

%% 4. Local slope in sliding 10-min windows (both recordings)
W = 600;
slope_win = @(v) arrayfun(@(i) polyfit((1:W)', v(i:i+W-1), 1) * [60/1000; 0], (1:60:numel(v)-W+1)');
sl_w = slope_win(mc);   tc_w = off + ((1:60:N1-W+1)' + W/2) / 60;   % shared clock
sl_e = slope_win(me);   tc_e = ((1:60:ne-W+1)' + W/2) / 60;
fprintf('10-min slopes, earlier recording: %+.3f to %+.3f mV/min\n', min(sl_e), max(sl_e));
fprintf('10-min slopes, baseline: %+.3f to %+.3f | after watering: min %+.3f mV/min\n', ...
        min(sl_w(tc_w < W0 - 5)), max(sl_w(tc_w < W0 - 5)), min(sl_w(tc_w > W1)));
neg = tc_w > W1 & tc_w < W1 + 30 & sl_w < 0;
fprintf('Negative-slope windows after watering: centres %.1f-%.1f min after watering\n', ...
        min(tc_w(neg)) - W1, max(tc_w(neg)) - W1);

%% 5. Fluctuation size by timescale (both recordings)
% Both large steps (15.5 and 56.4 min) are subtracted so every window can be used
% (a step looks like a huge fluctuation at every timescale). Each recording is
% band-pass filtered separately; 5 min at each recording's ends are left out of the
% statistics (filter edge effects). Size = rms in 5-min chunks.
ys = m1;
for t_step = [15.47 56.42]
    j = find(abs(t1 - t_step) < 0.01, 1);
    [~, jj] = max(abs(diff(ys(j-3:j+3))));   j = j - 3 + jj;
    ys(j:end) = ys(j:end) - (mean(ys(j+1:j+5)) - mean(ys(j-5:j-1)));
end
ys(dist) = interp1(find(~dist), ys(~dist), find(dist), 'linear', 'extrap');
bands = [0.05 0.45; 0.01 0.05; 0.002 0.01];   band_names = {'2-20 s', '20-100 s', '100-500 s'};
Fe = zeros(ne, 3);   Fw = zeros(N1, 3);
for k = 1:3
    [z, pp, g] = butter(2, bands(k, :) / 0.5);   [sos, g] = zp2sos(z, pp, g);
    Fe(:, k) = filtfilt(sos, g, detrend(me));
    Fw(:, k) = filtfilt(sos, g, detrend(ys));
end
edge = 5;   ch = 300;
per_names = {'earlier recording', 'baseline', '0-30 min after', '30-67 min after'};
per_def = {{te, Fe, te(1) + edge, te(end) - edge}, {tw, Fw, tw(1) + edge, W0 - 0.5}, ...
           {tw, Fw, W1 + 0.5, W1 + 30},            {tw, Fw, W1 + 30, tw(end) - edge}};
R = cell(4, 1);   Rt = cell(4, 1);
for q = 1:4
    [T, F, ta, tb] = per_def{q}{:};
    s = find(T >= ta, 1):ch:find(T <= tb, 1, 'last') - ch + 1;
    R{q}  = cell2mat(arrayfun(@(i) sqrt(mean(F(i:i+ch-1, :).^2)), s', 'UniformOutput', false));
    Rt{q} = T(s + ch/2);
    fprintf('Fluctuation size, %-17s (%d chunks): %s %.1f | %s %.1f | %s %.1f uV rms\n', per_names{q}, ...
            numel(s), band_names{1}, median(R{q}(:, 1)), band_names{2}, median(R{q}(:, 2)), ...
            band_names{3}, median(R{q}(:, 3)));
end
% does watering add anything beyond the steady growth seen before it?
Tpre = [Rt{1}; Rt{2}];   Tpost = [Rt{3}; Rt{4}];   growth = zeros(3, 2);
for k = 1:3
    Rpre = [R{1}(:, k); R{2}(:, k)];   Rpost = [R{3}(:, k); R{4}(:, k)];
    growth(k, :) = polyfit(Tpre, log(Rpre), 1);
    ratio = Rpost ./ exp(polyval(growth(k, :), Tpost));
    spread = Rpre ./ exp(polyval(growth(k, :), Tpre));
    fprintf('  %-9s grew x%.2f per 30 min before watering; after: median %.2f x the projection (pre-watering scatter %.2f-%.2f)\n', ...
            band_names{k}, exp(growth(k, 1) * 30), median(ratio), min(spread), max(spread));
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

% Fig 3: local slope, both recordings
f3 = figure('Visible', 'off', 'Position', [40 40 1400 450], 'Color', 'w');
ax = axes(f3); hold(ax, 'on');
plot(ax, tc_e, sl_e, 'Color', col.ink2, 'LineWidth', 1.8);
plot(ax, tc_w, sl_w, 'Color', col.blue, 'LineWidth', 1.8);
yline(ax, 0, 'Color', col.ink2, 'HandleVisibility', 'off');
shade(ax, W0, W1); tidy(ax); ylabel(ax, 'mV/min'); xlabel(ax, 'minutes since 16:52');
legend(ax, {'earlier recording', 'watering recording'}, 'Box', 'off', 'Location', 'northeast');
title(ax, 'Local slope (10-min windows, at window centre): clearly negative only in the ~20 min after watering');
xlim(ax, [0 tw(end)]);
exportgraphics(f3, fullfile(out_dir, 'fig3_slope.png'), 'Resolution', 130);

% Fig 5: fluctuations, four views
per_col = {col.grey, col.ink2, col.blue, col.orange};
f5 = figure('Visible', 'off', 'Position', [40 40 1500 1050], 'Color', 'w');
tl = tiledlayout(3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
% (a) the 20-100 s wobble itself
ax = nexttile(tl, [1 2]); hold(ax, 'on');
ke = te > te(1) + edge & te < te(end) - edge;   kw = tw > tw(1) + edge & tw < tw(end) - edge;
plot(ax, te(ke), Fe(ke, 2), 'Color', col.ink2, 'LineWidth', 0.8);
plot(ax, tw(kw), Fw(kw, 2), 'Color', col.blue, 'LineWidth', 0.8);
shade(ax, W0, W1); tidy(ax); xlim(ax, [0 tw(end)]); ylabel(ax, '\muV'); xlabel(ax, 'minutes since 16:52');
title(ax, 'The 20-100 s wobble itself (band-pass filtered; steps removed): it grows through the whole session');
legend(ax, {'earlier recording', 'watering recording'}, 'Box', 'off', 'Location', 'northwest');
% (b) size over time vs the growth projected from before watering
ax = nexttile(tl); hold(ax, 'on');
mk = {'o', 's', '^'};   bcol = {col.orange, col.blue, col.ink2};
tt = linspace(0, tw(end), 200);
for k = 1:3
    for q = 1:4
        plot(ax, Rt{q}, R{q}(:, k), mk{k}, 'MarkerSize', 7, 'MarkerFaceColor', bcol{k}, ...
             'MarkerEdgeColor', 'w', 'HandleVisibility', 'off');
    end
    plot(ax, tt, exp(polyval(growth(k, :), tt)), '--', 'Color', bcol{k}, 'LineWidth', 1.5);
end
shade(ax, W0, W1); tidy(ax); set(ax, 'YScale', 'log'); xlim(ax, [0 tw(end)]);
ylabel(ax, '\muV rms'); xlabel(ax, 'minutes since 16:52');
legend(ax, band_names, 'Box', 'off', 'Location', 'southeast', 'Orientation', 'horizontal');
title(ax, {'Size per 5-min chunk; dashed = growth before watering, projected', ...
           'After watering: about what the earlier growth predicts'});
% (c) bars per period
ax = nexttile(tl); hold(ax, 'on');
med = cell2mat(cellfun(@(r) median(r, 1), R, 'UniformOutput', false));   % 4 periods x 3 bands
hb = bar(ax, 1:3, med', 'grouped', 'EdgeColor', 'none', 'BarWidth', 0.85);
for q = 1:4
    hb(q).FaceColor = per_col{q};
    xq = hb(q).XEndPoints;
    for k = 1:3
        plot(ax, repmat(xq(k), size(R{q}, 1), 1), R{q}(:, k), 'o', 'MarkerSize', 4, ...
             'MarkerFaceColor', 'w', 'MarkerEdgeColor', col.ink2, 'HandleVisibility', 'off');
    end
end
tidy(ax); set(ax, 'XTick', 1:3, 'XTickLabel', strcat(band_names, ' wobble'), 'XGrid', 'off');
ylabel(ax, '\muV rms');
legend(ax, per_names, 'Box', 'off', 'Location', 'northwest');
title(ax, {'Wobble size by period', 'bar = median, dots = 5-min chunks'});
% (d) spectra by period
ax = nexttile(tl, [1 2]); hold(ax, 'on');
segs = {me(te > te(1) + 1), ys(tw < W0 - 0.5), ys(tw > W1 + 0.5 & tw < W1 + 30), ys(tw > W1 + 30)};
for q = 1:4
    [pxx, f] = pwelch(detrend(segs{q}), hann(600), 300, 1200, 1);
    k = f >= 1/600 & f <= 0.5;
    plot(ax, 1 ./ f(k), sqrt(pxx(k)), 'Color', per_col{q}, 'LineWidth', 1.8);
end
tidy(ax); set(ax, 'XScale', 'log', 'YScale', 'log', 'XDir', 'reverse', 'XTick', [2 5 10 20 50 100 200 500]);
xlabel(ax, 'period (s)'); ylabel(ax, 'amplitude (\muV/\surdHz)');
legend(ax, per_names, 'Box', 'off', 'Location', 'northeast');
title(ax, 'Amplitude spectra (steps removed, trend removed): slow wobble rises period by period');
exportgraphics(f5, fullfile(out_dir, 'fig5_fluctuations.png'), 'Resolution', 130);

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
