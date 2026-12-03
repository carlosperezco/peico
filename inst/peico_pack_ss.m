## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{rp} =} peico_pack_ss (@var{A}, @var{B}, @var{C}, @var{D}, @var{x0})
## Pack a state space model into the real-parameter vector used by the
## @code{"ss"} and @code{"dss"} kernels.
##
## Layout: @code{[n m p A(:)' B(:)' C(:)' D(:)' x0']} with the matrices
## stored row by row.  @var{B} or @var{D} may be empty for systems without
## inputs; @var{D} may be the scalar 0; @var{x0} may be empty (zeros).
## Helper for library authors.
## @seealso{peico_pack_tf}
## @end deftypefn

function rp = peico_pack_ss (A, B, C, D, x0)

  if (nargin < 5)
    x0 = [];
  endif
  n = rows (A);
  if (columns (A) != n)
    error ("A must be square");
  endif
  if (isempty (C))
    error ("C must not be empty");
  endif
  p = rows (C);
  if (isempty (B))
    B = zeros (n, 0);
  endif
  m = columns (B);
  if (rows (B) != n)
    error ("B must have %d rows (like A)", n);
  endif
  if (columns (C) != n)
    error ("C must have %d columns (like A)", n);
  endif
  if (isempty (D) || (isscalar (D) && D == 0))
    D = zeros (p, m);
  endif
  if (rows (D) != p || columns (D) != m)
    error ("D must be %dx%d", p, m);
  endif
  if (isempty (x0))
    x0 = zeros (n, 1);
  endif
  if (numel (x0) == 1 && n > 1)
    x0 = x0 * ones (n, 1);
  endif
  if (numel (x0) != n)
    error ("x0 must have %d elements", n);
  endif
  At = double (A).'; Bt = double (B).'; Ct = double (C).'; Dt = double (D).';
  rp = [n m p At(:).' Bt(:).' Ct(:).' Dt(:).' double(x0(:)).'];

endfunction
