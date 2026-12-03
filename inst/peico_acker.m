## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{K} =} peico_acker (@var{A}, @var{B}, @var{p})
## Pole placement for single-input systems by Ackermann's formula.
##
## Returns the row vector @var{K} such that the eigenvalues of
## @code{A - B*K} are the elements of @var{p}.  For an observer gain use
## duality: @code{L = peico_acker (A', C', p)'}.
##
## @code{K = [0 @dots{} 0 1] * inv ([B, A*B, @dots{}, A^(n-1)*B]) * phi(A)},
## where @code{phi} is the desired characteristic polynomial.  Included so
## the examples do not depend on other packages; for multi-input systems
## or badly conditioned problems use the @code{control} package.
## @end deftypefn

function K = peico_acker (A, B, p)

  n = rows (A);
  if (columns (A) != n || rows (B) != n || columns (B) != 1)
    error ("peico_acker: A must be n x n and B n x 1");
  endif
  if (numel (p) != n)
    error ("peico_acker: %d poles are needed", n);
  endif
  Co = zeros (n);
  v = B;
  for k = 1:n
    Co(:,k) = v;
    v = A * v;
  endfor
  if (rank (Co) < n)
    error ("peico_acker: the system is not controllable");
  endif
  phi = real (poly (p));
  PA = zeros (n);
  for k = 1:numel (phi)
    PA = PA * A + phi(k) * eye (n);       # Horner: polyvalm
  endfor
  e = zeros (1, n);
  e(n) = 1;
  K = (e / Co) * PA;

endfunction

%!test
%! A = [0 1; -2 -0.5]; B = [0; 1];
%! K = peico_acker (A, B, [-2 -3]);
%! assert (K, [4 4.5], 1e-10);
%! assert (sort (eig (A - B*K)), [-3; -2], 1e-10);
