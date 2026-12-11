function m = trackOSPAMetric(varargin)
% Octave shim for MATLAB Sensor Fusion & Tracking Toolbox trackOSPAMetric
% (only what I-ASM uses: Metric="OSPA", LabelingError=0, Distance='posabserr').
% Returns a function handle  [ospa, loc, card] = m(tracks, truths).
% Track position = State([1 3 5]); truth position = Position.
% OSPA (Schuhmacher et al. 2008) with cutoff c and order p; optimal assignment by
% the Hungarian algorithm (munkres.m bundled with the repo).
  c = 1; p = 1;
  if numel(varargin) == 5 && ~any(strcmpi(varargin{1}, {'Metric','LabelingError','CutoffDistance','Order','Distance'}))
    % Octave 8 parses the MATLAB call  trackOSPAMetric(Metric="OSPA", LabelingError=0,
    % CutoffDistance=c, Order=p, Distance='posabserr')  as assignments and passes only the
    % values, positionally, in the order used by calculate_OSPA_distance.m.
    c = varargin{3}; p = varargin{4};
  else
    for k = 1:2:numel(varargin)
      switch lower(varargin{k})
        case 'cutoffdistance', c = varargin{k+1};
        case 'order',          p = varargin{k+1};
      end
    end
  end
  m = @(tracks, truths) ospa_eval(tracks, truths, c, p);
end

function [ospa, loc, card] = ospa_eval(tracks, truths, c, p)
  m = numel(tracks); n = numel(truths);
  X = zeros(m, 3); Y = zeros(n, 3);
  for i = 1:m, s = tracks(i).State(:); X(i,:) = s([1 3 5]).'; end
  for j = 1:n, Y(j,:) = truths(j).Position(:).'; end
  N = max(m, n);
  if N == 0, ospa = 0; loc = 0; card = 0; return; end
  D = zeros(m, n);
  for i = 1:m
    D(i,:) = min(c, sqrt(sum((Y - X(i,:)).^2, 2))).';
  end
  if m > 0 && n > 0
    assign = munkres(D.^p);         % logical assignment matrix (bundled munkres.m)
    [ri, ci] = find(assign);
    locSum = sum(D(sub2ind(size(D), ri, ci)).^p);
  else
    locSum = 0;
  end
  cardSum = c^p * abs(m - n);
  loc  = (locSum / N)^(1/p);
  card = (cardSum / N)^(1/p);
  ospa = ((locSum + cardSum) / N)^(1/p);
end
