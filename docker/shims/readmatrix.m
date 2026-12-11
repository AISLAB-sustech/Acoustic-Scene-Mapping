function M = readmatrix(fname, varargin)
% Octave shim for MATLAB readmatrix: real .xlsx/.ods (zip container) via octave-io xlsread,
% anything else (incl. CSV text written by the writematrix shim under an .xlsx name) via dlmread.
  fname = char(fname);
  fid = fopen(fname, 'r'); magic = fread(fid, 2, 'uint8=>char')'; fclose(fid);
  if strcmp(magic, 'PK')
    pkg load io
    M = xlsread(fname);
  else
    M = dlmread(fname, ',');
  end
end
