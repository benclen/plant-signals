function compact_recording(file)
% COMPACT_RECORDING  Rewrite a recording in one go, so it takes far less disk space.
%
%   compact_recording(file)
%
% Recorders grow the .mat file every 10 s while recording, which leaves it
% many times larger than its contents (a 30-min recording: 260 MB instead of
% ~5 MB). Saving the same variables again in one go fixes that. The new file
% is written alongside, checked to hold identical data, and only then replaces
% the original. Called automatically at the end of each recording; can also be
% run on older files (the data are unchanged).

s = load(file);
tmp = strrep(file, '.mat', '_compacting.mat');
save(tmp, '-struct', 's', '-v7.3');
check = load(tmp);
if ~isequaln(s, check)   % every variable, including markers and meta
    delete(tmp);
    warning('compact_recording: copy did not match, original kept: %s', file);
    return
end
before = dir(file).bytes;
movefile(tmp, file, 'f');
fprintf('Compacted %s: %.0f MB -> %.1f MB\n', file, before/1e6, dir(file).bytes/1e6);
end
