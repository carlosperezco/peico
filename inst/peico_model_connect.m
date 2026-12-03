## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{model} =} peico_model_connect (@var{model}, @var{src}, @var{src_port}, @var{dst}, @var{dst_port})
## Connect output @var{src_port} of block @var{src} to input
## @var{dst_port} of block @var{dst}.  Blocks are given by id or name;
## ports are numbered from 1.  An output may feed several inputs, but
## every input accepts only one connection.
## @seealso{peico_model_add, peico_model_disconnect}
## @end deftypefn

function m = peico_model_connect (m, src, sp, dst, dp)

  i = peico_model_find (m, src);
  j = peico_model_find (m, dst);
  [~, nout] = peico_model_ports (m, i);
  [nin, ~]  = peico_model_ports (m, j);
  if (sp < 1 || sp > nout)
    error ("peico:port", "Peico: block '%s' has no output %d",
           m.blocks(i).name, sp);
  endif
  if (dp < 1 || dp > nin)
    error ("peico:port", "Peico: block '%s' has no input %d",
           m.blocks(j).name, dp);
  endif
  sid = m.blocks(i).id;
  did = m.blocks(j).id;
  if (any (m.links(:,3) == did & m.links(:,4) == dp))
    error ("peico:busy", "Peico: input %d of block '%s' is already connected",
           dp, m.blocks(j).name);
  endif
  m.links(end+1,:) = [sid sp did dp];

endfunction
