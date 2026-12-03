## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{info} =} peico_check (@var{model})
## Check a model without simulating it.
##
## Verifies that every input is connected, infers the width of every
## signal (vectors), checks that the dimensions agree and that there are
## no algebraic loops (feedback loops made only of blocks with direct
## feedthrough).  An error describing the problem is thrown otherwise.
##
## @var{info} has the fields @code{widths} (cell, output widths of every
## block), @code{order} (execution order), @code{nstates} (number of
## continuous states) and @code{ids} (block ids in the same order as
## @code{widths}).
## @seealso{peico_sim}
## @end deftypefn

function info = peico_check (m)

  if (ischar (m))
    m = peico_load (m);
  endif
  C = peico_compile (m);
  C.mode = "check";
  info = __peico_sim__ (C);
  info.ids = C.ids;

endfunction

%!test
%! m = peico_model_new ();
%! m = peico_model_add (m, "Constant", [0 0], "name", "c", "value", "[1 2 3]");
%! m = peico_model_add (m, "Gain", [100 0], "name", "g", "K", "ones (2, 3)");
%! m = peico_model_add (m, "Terminator", [200 0], "name", "t");
%! m = peico_model_connect (m, "c", 1, "g", 1);
%! m = peico_model_connect (m, "g", 1, "t", 1);
%! info = peico_check (m);
%! assert (info.widths{2}, 2);

%!error <Algebraic loop>
%! m = peico_model_new ();
%! m = peico_model_add (m, "Constant", [0 0], "name", "c");
%! m = peico_model_add (m, "Sum", [100 0], "name", "s", "signs", "+-");
%! m = peico_model_add (m, "Gain", [200 0], "name", "g", "K", "0.5");
%! m = peico_model_connect (m, "c", 1, "s", 1);
%! m = peico_model_connect (m, "s", 1, "g", 1);
%! m = peico_model_connect (m, "g", 1, "s", 2);
%! peico_check (m);

%!error <different widths>
%! m = peico_model_new ();
%! m = peico_model_add (m, "Constant", [0 0], "name", "a", "value", "[1 2]");
%! m = peico_model_add (m, "Constant", [0 80], "name", "b", "value", "[1 2 3]");
%! m = peico_model_add (m, "Sum", [100 0], "name", "s", "signs", "++");
%! m = peico_model_connect (m, "a", 1, "s", 1);
%! m = peico_model_connect (m, "b", 1, "s", 2);
%! peico_check (m);
