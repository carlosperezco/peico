## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## [inxy, outxy] = gui_ports (pos, nin, nout)
## Canvas coordinates of the ports of a block at pos = [x y w h]:
## inputs on the left edge, outputs on the right edge, evenly spaced.

function [inxy, outxy] = gui_ports (pos, nin, nout)

  x = pos(1); y = pos(2); w = pos(3); h = pos(4);
  if (nin > 0)
    yy = y + h * (1:nin).' / (nin + 1);
    inxy = [repmat(x, nin, 1), round(yy)];
  else
    inxy = zeros (0, 2);
  endif
  if (nout > 0)
    yy = y + h * (1:nout).' / (nout + 1);
    outxy = [repmat(x + w, nout, 1), round(yy)];
  else
    outxy = zeros (0, 2);
  endif

endfunction
