function h = gobjects(varargin)
% Octave shim for MATLAB gobjects: preallocate an array of graphics handles.
  if nargin == 0, h = []; else, h = NaN(varargin{:}); end
end
