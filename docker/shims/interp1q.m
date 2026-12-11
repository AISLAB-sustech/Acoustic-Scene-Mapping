function yi = interp1q(x, Y, xi)
% Octave shim for MATLAB interp1q (quick 1-D linear interpolation, NaN outside range).
  yi = interp1(x, Y, xi, 'linear');
end
