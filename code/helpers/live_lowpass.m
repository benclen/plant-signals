function [out, lp] = live_lowpass(varargin)
% LIVE_LOWPASS  Low-pass filter for the live plot, applied chunk by chunk.
%
%   lp = live_lowpass(fc, fs)          % set up: cutoff fc (Hz), sample rate fs
%   [y, lp] = live_lowpass(lp, x)      % filter a chunk x (samples x channels)
%
% 4th-order Butterworth, causal (so it can run as data arrive; adds a delay
% of about 0.1 s at 5 Hz). The filter state carries over between chunks, and
% starts at the first sample's value so the trace doesn't swing up from zero.
% Only for display: saved data are never filtered.

if isnumeric(varargin{1})
    [fc, fs] = varargin{1:2};
    [lp.b, lp.a] = butter(4, fc / (fs/2));
    % filter state after a long run of ones = steady state for a DC input of 1
    [~, lp.z_unit] = filter(lp.b, lp.a, ones(round(20 * fs / fc), 1));
    lp.z = [];
    out = lp;
    return
end

[lp, x] = varargin{1:2};
if isempty(lp.z)
    lp.z = lp.z_unit * x(1, :);
end
[out, lp.z] = filter(lp.b, lp.a, x, lp.z, 1);   % dim 1: also right for 1-sample chunks
end
