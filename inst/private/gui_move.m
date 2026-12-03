## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## G = gui_move (G, i, xy)
## Move block index i to the top-left position xy, updating only its own
## graphics and the links attached to it (fast path used while dragging).

function G = gui_move (G, i, xy)

  blk = G.model.blocks(i);
  d = xy - blk.pos(1:2);
  if (! any (d))
    return;
  endif
  G.model.blocks(i).pos(1:2) = xy;
  g = G.gfx(i);

  shift (g.box, d);
  shift_text (g.icon, d);
  shift_text (g.name, d);
  shift (g.pin, d);
  shift (g.pout, d);
  if (rows (g.inxy))
    g.inxy = g.inxy + d;
  endif
  if (rows (g.outxy))
    g.outxy = g.outxy + d;
  endif
  G.gfx(i) = g;

  ## re-route the attached links
  id = blk.id;
  L = G.model.links;
  ids = [G.model.blocks.id];
  for r = find (L(:,1) == id | L(:,3) == id).'
    if (! ishghandle (G.lgfx(r,1)))
      continue;
    endif
    a = find (ids == L(r,1), 1);
    b = find (ids == L(r,3), 1);
    p1 = G.gfx(a).outxy(L(r,2),:);
    p2 = G.gfx(b).inxy(L(r,4),:);
    [X, Y] = gui_route (p1, p2);
    set (G.lgfx(r,1), "xdata", X, "ydata", Y);
    set (G.lgfx(r,2), "xdata", p2(1) - 3, "ydata", p2(2));
    if (ishghandle (G.lgfx(r,3)))
      set (G.lgfx(r,3), "position", [p1(1)+6, p1(2)-6, 0]);
    endif
  endfor

endfunction

function shift (h, d)
  if (ishghandle (h))
    set (h, "xdata", get (h, "xdata") + d(1), "ydata", get (h, "ydata") + d(2));
  endif
endfunction

function shift_text (h, d)
  if (ishghandle (h))
    p = get (h, "position");
    p(1:2) += d;
    set (h, "position", p);
  endif
endfunction
