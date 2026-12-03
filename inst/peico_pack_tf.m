## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{rp} =} peico_pack_tf (@var{num}, @var{den})
## Pack a transfer function (coefficients in descending powers of s or z)
## into the real-parameter vector used by the @code{"tf"} and @code{"dtf"}
## kernels: @code{[numel(num) numel(den) num den]}.
## Helper for library authors.
## @seealso{peico_pack_ss}
## @end deftypefn

function rp = peico_pack_tf (num, den)

  if (! isnumeric (num) || ! isnumeric (den) || isempty (num) || isempty (den)
      || ! isvector (num) || ! isvector (den))
    error ("numerator and denominator must be non empty vectors");
  endif
  num = double (num(:).');
  den = double (den(:).');
  ## leading zeros do not change the system
  num = num(find (num != 0, 1):end);
  den = den(find (den != 0, 1):end);
  if (isempty (den))
    error ("the denominator must not be zero");
  endif
  if (isempty (num))
    num = 0;
  endif
  if (numel (num) > numel (den))
    error ("the transfer function must be proper (deg num <= deg den)");
  endif
  rp = [numel(num) numel(den) num den];

endfunction
