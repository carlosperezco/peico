## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{model} =} peico_model_remove (@var{model}, @var{block})
## Remove a block (id or name) and all the links attached to it.
## @seealso{peico_model_add, peico_model_disconnect}
## @end deftypefn

function m = peico_model_remove (m, b)

  i = peico_model_find (m, b);
  id = m.blocks(i).id;
  m.blocks(i) = [];
  keep = m.links(:,1) != id & m.links(:,3) != id;
  m.links = m.links(keep,:);

endfunction
