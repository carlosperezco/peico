## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {[@var{model}, @var{id}] =} peico_model_add (@var{model}, @var{type}, @var{pos}, @var{param}, @var{value}, @dots{})
## Add a block to a model.
##
## @var{type} is a block type of any library (see @code{peico_libraries}),
## @var{pos} the position @code{[x y]} of its top-left corner (or
## @code{[x y width height]}).  Parameters are given as name/value pairs;
## values may be strings (Octave expressions) or numbers.  The special
## parameter @code{"name"} sets the block name (default: type + number).
## Returns the updated model and the id of the new block.
## @seealso{peico_model_new, peico_model_connect}
## @end deftypefn

function [m, id] = peico_model_add (m, type, pos, varargin)

  def = peico_libraries ("find", type);
  if (nargin < 3 || isempty (pos))
    pos = [20 20];
  endif
  if (numel (pos) == 2)
    pos = [pos(:).' def.size];
  endif

  P = peico_model_params (def, struct ());
  name = "";
  for k = 1:2:numel (varargin)
    key = varargin{k};
    val = varargin{k+1};
    if (strcmp (key, "name"))
      name = val;
      continue;
    endif
    if (! isfield (P, key))
      error ("peico_model_add: block '%s' has no parameter '%s'", type, key);
    endif
    P.(key) = to_text (val);
  endfor

  names = {m.blocks.name};
  if (isempty (name))
    k = 1;
    do
      name = sprintf ("%s%d", type, k);
      k += 1;
    until (! any (strcmp (name, names)))
  elseif (any (strcmp (name, names)))
    error ("peico_model_add: there is already a block named '%s'", name);
  endif

  id = m.nextid;
  m.nextid += 1;
  blk.id = id;
  blk.type = type;
  blk.name = name;
  blk.pos = double (pos(:).');
  blk.params = P;
  m.blocks(end+1) = blk;

endfunction

function s = to_text (v)
  if (ischar (v))
    s = v;
  elseif (isnumeric (v) || islogical (v))
    s = mat2str (double (v), 15);
  elseif (is_function_handle (v))
    s = func2str (v);
  else
    error ("peico_model_add: parameter values must be text or numbers");
  endif
endfunction
