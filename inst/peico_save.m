## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{file} =} peico_save (@var{model}, @var{file})
## Save a model to a @file{.peico} file (Octave text format: readable,
## diff-friendly and independent of the platform).
## @seealso{peico_load}
## @end deftypefn

function file = peico_save (model, file)

  [d, n, e] = fileparts (file);
  if (isempty (e))
    file = fullfile (d, [n ".peico"]);
  endif
  peico_model = model;
  save ("-text", file, "peico_model");

endfunction

%!test
%! m = peico_example ("pid");
%! f = [tempname() ".peico"];
%! peico_save (m, f);
%! m2 = peico_load (f);
%! delete (f);
%! assert (m2.links, m.links);
%! assert ({m2.blocks.name}, {m.blocks.name});
%! assert (m2.settings.init, m.settings.init);
