## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{model} =} peico_model_set (@var{model}, @var{block}, @var{prop}, @var{value}, @dots{})
## Change properties of a block (id or name).  @var{prop} may be a block
## parameter, @code{"name"} or @code{"pos"}.  If a parameter change
## reduces the number of ports, links to the removed ports are deleted.
## @seealso{peico_model_add}
## @end deftypefn

function m = peico_model_set (m, b, varargin)

  i = peico_model_find (m, b);
  blk = m.blocks(i);
  for k = 1:2:numel (varargin)
    key = varargin{k};
    val = varargin{k+1};
    switch (key)
      case "name"
        val = strtrim (val);
        if (isempty (val))
          error ("peico_model_set: the name cannot be empty");
        endif
        others = {m.blocks([1:i-1, i+1:end]).name};
        if (any (strcmp (val, others)))
          error ("peico_model_set: there is already a block named '%s'", val);
        endif
        blk.name = val;
      case "pos"
        if (numel (val) == 2)
          val = [val(:).' blk.pos(3:4)];
        endif
        blk.pos = double (val(:).');
      otherwise
        if (! isfield (blk.params, key))
          def = peico_libraries ("find", blk.type);
          if (! any (strcmp (key, {def.params.name})))
            error ("peico_model_set: block '%s' has no parameter '%s'",
                   blk.name, key);
          endif
        endif
        if (isnumeric (val) || islogical (val))
          val = mat2str (double (val), 15);
        endif
        blk.params.(key) = val;
    endswitch
  endfor
  m.blocks(i) = blk;

  ## drop links to ports that no longer exist
  [nin, nout] = peico_model_ports (m, i);
  id = blk.id;
  bad = (m.links(:,1) == id & m.links(:,2) > nout) ...
        | (m.links(:,3) == id & m.links(:,4) > nin);
  m.links(bad,:) = [];

endfunction
