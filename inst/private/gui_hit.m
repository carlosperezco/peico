## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## h = gui_hit (G, p)
## What is under the canvas point p = [x y]?
##   h.kind : "out" | "in" | "block" | "link" | "none"
##   h.idx  : block index, h.id : block id, h.port : port number,
##   h.row  : link row.
## Ports are tested first (they sit on the block edges), then blocks
## (top-most first), then links.

function h = gui_hit (G, p)

  h = struct ("kind", "none", "idx", 0, "id", 0, "port", 0, "row", 0);
  tol = 7 * G.scale;
  n = numel (G.gfx);

  for i = n:-1:1
    g = G.gfx(i);
    if (rows (g.outxy))
      [dm, k] = min (hypot (g.outxy(:,1) + 3 - p(1), g.outxy(:,2) - p(2)));
      if (dm <= tol)
        h = struct ("kind", "out", "idx", i, "id", g.id, "port", k, "row", 0);
        return;
      endif
    endif
    if (rows (g.inxy))
      [dm, k] = min (hypot (g.inxy(:,1) - 3 - p(1), g.inxy(:,2) - p(2)));
      if (dm <= tol)
        h = struct ("kind", "in", "idx", i, "id", g.id, "port", k, "row", 0);
        return;
      endif
    endif
  endfor

  for i = n:-1:1
    pos = G.model.blocks(i).pos;
    if (p(1) >= pos(1) && p(1) <= pos(1) + pos(3)
        && p(2) >= pos(2) && p(2) <= pos(2) + pos(4))
      h = struct ("kind", "block", "idx", i, "id", G.gfx(i).id, "port", 0,
                  "row", 0);
      return;
    endif
  endfor

  best = tol;
  for r = 1:rows (G.lgfx)
    if (! ishghandle (G.lgfx(r,1)))
      continue;
    endif
    X = get (G.lgfx(r,1), "xdata");
    Y = get (G.lgfx(r,1), "ydata");
    for s = 1:numel (X) - 1
      d = seg_dist (p, [X(s) Y(s)], [X(s+1) Y(s+1)]);
      if (d <= best)
        best = d;
        h = struct ("kind", "link", "idx", 0, "id", 0, "port", 0, "row", r);
      endif
    endfor
  endfor

endfunction

function d = seg_dist (p, a, b)
  v = b - a;
  L2 = v * v.';
  if (L2 == 0)
    d = norm (p - a);
    return;
  endif
  t = max (0, min (1, ((p - a) * v.') / L2));
  d = norm (p - (a + t * v));
endfunction
