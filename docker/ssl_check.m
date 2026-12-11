% Recompute DoA estimates with the repo's SSL front end (functions/SSL.m -> MBSS Locate)
% from the bundled 6-channel recordings and compare with the bundled DoA tables
% exp_data/arrangement_*/azimuth/azEst_<method>.xlsx (which ASM_offline.m consumes).
% Env: SSL_FILES = number of recordings per arrangement (or "all"), SSL_METHODS (comma list).
warning('off', 'all');
addpath('functions', '/asm/docker/shims', 'mbss_locate/v2.0/localization_tools', ...
        'mbss_locate/v2.0/localization_tools/pair_angular_meths');
pkg load io
nf = getenv('SSL_FILES'); methods = strsplit(getenv('SSL_METHODS'), ',');
tol = 2; % deg
tot = 0; hit = 0; nexact = 0; nrows = 0;
for arr = {'I', 'II'}
  files = dir(fullfile('exp_data', ['arrangement_' arr{1}], 'audio', '*.wav'));
  n = numel(files); if ~strcmpi(nf, 'all'), n = min(n, str2double(nf)); end
  for m = methods
    ref = readmatrix(fullfile('exp_data', ['arrangement_' arr{1}], 'azimuth', ['azEst_' m{1} '.xlsx']));
    for k = 1:n
      evalc('az = SSL(fullfile(files(k).folder, files(k).name), m{1});');
      az = az(:).'; r = ref(k, :); r = r(~isnan(r));
      d = abs(mod(az' - r + 180, 360) - 180);          % |az_i - ref_j| circular
      matched = sum(min(d, [], 2) <= tol);
      tot = tot + numel(az); hit = hit + matched; nrows = nrows + 1;
      nexact = nexact + isequal(sort(az), sort(r));
      fprintf('[ssl] arr=%-2s %-8s %-11s computed=[%s] table=[%s] matched %d/%d\n', arr{1}, m{1}, ...
              files(k).name, num2str(az), num2str(r), matched, numel(az));
    end
  end
end
fprintf('[ssl] SUMMARY recordings=%d DoAs=%d within_%ddeg=%d (%.1f%%) identical_rows=%d\n', ...
        nrows, tot, tol, hit, 100*hit/tot, nexact);
