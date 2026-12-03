## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{i} =} peico_model_find (@var{model}, @var{block})
## Index in @code{@var{model}.blocks} of a block given by its id (number)
## or its name (string).  Throws an error if it does not exist.
## @end deftypefn

function i = peico_model_find (m, b)

  if (ischar (b))
    i = find (strcmp ({m.blocks.name}, b), 1);
    what = b;
  else
    i = find ([m.blocks.id] == b, 1);
    what = sprintf ("#%d", b);
  endif
  if (isempty (i))
    error ("peico:noblock", "Peico: block %s not found", what);
  endif

endfunction
