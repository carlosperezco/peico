## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{model} =} peico_model_disconnect (@var{model}, @var{row})
## @deftypefnx {} {@var{model} =} peico_model_disconnect (@var{model}, @var{dst}, @var{dst_port})
## Remove a link, given by its row in @code{@var{model}.links} or by the
## input it feeds (block id or name and port).
## @seealso{peico_model_connect}
## @end deftypefn

function m = peico_model_disconnect (m, a, b)

  if (nargin == 3)
    j = peico_model_find (m, a);
    row = find (m.links(:,3) == m.blocks(j).id & m.links(:,4) == b);
  else
    row = a;
  endif
  if (isempty (row) || any (row < 1 | row > rows (m.links)))
    error ("peico_model_disconnect: no such link");
  endif
  m.links(row,:) = [];

endfunction
