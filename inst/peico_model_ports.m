## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {[@var{nin}, @var{nout}] =} peico_model_ports (@var{model}, @var{i})
## Number of input and output ports of block index @var{i} (they may
## depend on its parameters, e.g. the signs of a Sum block).
## @end deftypefn

function [nin, nout] = peico_model_ports (m, i)

  blk = m.blocks(i);
  def = peico_libraries ("find", blk.type);
  P = peico_model_params (def, blk.params);
  nin  = count (def.nin, P);
  nout = count (def.nout, P);

endfunction

function n = count (spec, P)
  if (is_function_handle (spec))
    try
      n = spec (P);
    catch
      n = 1;
    end_try_catch
  else
    n = spec;
  endif
  n = max (0, round (double (n(1))));
endfunction
