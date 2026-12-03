## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{P} =} peico_model_params (@var{def}, @var{params})
## Complete the parameter texts of a block with the defaults of its
## definition @var{def} (parameters added to a library after a model was
## saved get their default value).
## @end deftypefn

function P = peico_model_params (def, params)

  P = struct ();
  for k = 1:numel (def.params)
    nm = def.params(k).name;
    if (isstruct (params) && isfield (params, nm))
      P.(nm) = params.(nm);
    else
      P.(nm) = def.params(k).default;
    endif
  endfor

endfunction
