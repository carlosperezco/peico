## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## [X, Y] = gui_route (p1, p2)
## Orthogonal path from an output port p1 to an input port p2.

function [X, Y] = gui_route (p1, p2)

  x1 = p1(1); y1 = p1(2); x2 = p2(1); y2 = p2(2);
  if (x2 >= x1 + 20)
    xm = round ((x1 + x2) / 2);
    X = [x1 xm xm x2];
    Y = [y1 y1 y2 y2];
  else
    ## feedback: leave to the right, run below and come back from the left
    d = 15;
    if (abs (y1 - y2) > 60)
      ym = round ((y1 + y2) / 2);
    else
      ym = max (y1, y2) + 45;
    endif
    X = [x1 x1+d x1+d x2-d x2-d x2];
    Y = [y1 y1 ym ym y2 y2];
  endif

endfunction
