function append_recording_log(log_file, file, meta, n_markers)
% APPEND_RECORDING_LOG  Add one line per recording to data/recording_log.csv,
% so settings can be compared at a glance.

new_file = ~isfile(log_file);
fid = fopen(log_file, 'a');
if new_file
    fprintf(fid, 'start_time,file,label,plant,electrodes,gain,duration_s,fs_measured,n_markers,notes\n');
end
q = @(s) ['"' strrep(char(s), '"', '""') '"'];
[~, name, ext] = fileparts(file);
fprintf(fid, '%s,%s,%s,%s,%s,%g,%.1f,%.2f,%d,%s\n', meta.start_time, q([name ext]), ...
        q(meta.label), q(meta.plant), q(meta.electrodes), meta.gain, meta.duration_s, ...
        meta.fs_measured, n_markers, q(meta.notes));
fclose(fid);
end
