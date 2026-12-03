## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{v} =} peico_eval (@var{expr})
## @deftypefnx {} {@var{v} =} peico_eval (@var{expr}, @var{default})
## Evaluate a block parameter text in the base workspace.
##
## Plain numbers are converted directly (fast path).  If @var{default} is
## given, it is returned when the evaluation fails instead of throwing an
## error; this is useful to compute the number of ports while the user is
## still editing a model.
## @end deftypefn

function v = peico_eval (expr, default)

  if (! ischar (expr))
    v = expr;
    return;
  endif
  v = str2double (expr);
  if (! isnan (v) || strcmpi (strtrim (expr), "nan"))
    return;
  endif
  try
    v = evalin ("base", expr);
  catch err
    if (nargin > 1)
      v = default;
    else
      rethrow (err);
    endif
  end_try_catch

endfunction
