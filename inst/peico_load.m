## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{model} =} peico_load (@var{file})
## Load a model saved with @code{peico_save}.
## @seealso{peico_save, peico}
## @end deftypefn

function m = peico_load (file)

  if (! exist (file, "file"))
    error ("peico_load: file '%s' not found", file);
  endif
  S = load ("-text", file);
  if (! isfield (S, "peico_model"))
    error ("peico_load: '%s' is not a Peico model", file);
  endif
  m = S.peico_model;

  ## complete fields that older files may lack
  ref = peico_model_new ();
  for f = fieldnames (ref).'
    if (! isfield (m, f{1}))
      m.(f{1}) = ref.(f{1});
    endif
  endfor
  for f = fieldnames (ref.settings).'
    if (! isfield (m.settings, f{1}))
      m.settings.(f{1}) = ref.settings.(f{1});
    endif
  endfor
  if (isempty (m.blocks))
    m.blocks = ref.blocks;
  endif
  if (isempty (m.links))
    m.links = zeros (0, 4);
  endif
  if (isempty (m.blocks))
    m.nextid = max (m.nextid, 1);
  else
    m.nextid = max (m.nextid, max ([m.blocks.id]) + 1);
  endif

endfunction
