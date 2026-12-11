function lambda = wrapToPi(lambda)
% Octave shim for MATLAB Mapping Toolbox wrapToPi: wrap angle (rad) to [-pi, pi].
  q = (lambda < -pi) | (pi < lambda);
  lambda(q) = mod(lambda(q) + pi, 2*pi) - pi;
end
