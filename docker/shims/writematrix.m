function writematrix(A, fname, varargin)
% Octave shim for MATLAB writematrix. Writes CSV text (even for .xlsx names);
% the matching readmatrix shim reads it back. Supports 'WriteMode','append'.
  fname = char(fname);
  append = false;
  for k = 1:2:numel(varargin)
    if strcmpi(varargin{k}, 'WriteMode') && strcmpi(varargin{k+1}, 'append'), append = true; end
  end
  if append, dlmwrite(fname, A, '-append', 'precision', '%.10g');
  else,      dlmwrite(fname, A, 'precision', '%.10g'); end
end
