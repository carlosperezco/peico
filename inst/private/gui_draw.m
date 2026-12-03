## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## G = gui_draw (G)
## Redraw the whole diagram (blocks and links) on the canvas G.ax.
## Graphics handles and port coordinates are cached in G.gfx / G.lgfx so
## that dragging and hit testing never need to query the libraries.

function G = gui_draw (G)

  ax = G.ax;
  delete (get (ax, "children"));
  G.temp = [];

  m = G.model;
  n = numel (m.blocks);
  fs = font_size (G.scale);
  empty = struct ("id", 0, "box", NaN, "icon", NaN, "name", NaN,
                  "pin", NaN, "pout", NaN, "inxy", zeros (0, 2),
                  "outxy", zeros (0, 2));
  G.gfx = repmat (empty, 1, n);

  ## blocks: compute ports first (links need them), draw after the links
  defs = cell (1, n);
  for i = 1:n
    blk = m.blocks(i);
    try
      defs{i} = peico_libraries ("find", blk.type);
      [nin, nout] = peico_model_ports (m, i);
    catch
      defs{i} = [];
      nin = 0; nout = 0;
    end_try_catch
    [G.gfx(i).inxy, G.gfx(i).outxy] = gui_ports (blk.pos, nin, nout);
    G.gfx(i).id = blk.id;
  endfor

  ## links
  ids = [m.blocks.id];
  L = m.links;
  G.lgfx = NaN (rows (L), 3);
  for r = 1:rows (L)
    i = find (ids == L(r,1), 1);
    j = find (ids == L(r,3), 1);
    if (isempty (i) || isempty (j) || L(r,2) > rows (G.gfx(i).outxy)
        || L(r,4) > rows (G.gfx(j).inxy))
      continue;
    endif
    p1 = G.gfx(i).outxy(L(r,2),:);
    p2 = G.gfx(j).inxy(L(r,4),:);
    G.lgfx(r,:) = draw_link (G, ax, p1, p2, r == G.sellink,
                             link_width (G, L(r,1), L(r,2)), fs);
  endfor

  for i = 1:n
    G.gfx(i) = draw_block (G, ax, m.blocks(i), defs{i}, G.gfx(i),
                           m.blocks(i).id == G.sel, fs);
  endfor

endfunction

function fs = font_size (scale)
  fs = max (5, min (14, round (9 / scale)));
endfunction

function w = link_width (G, id, port)
  ## width of the signal (known after a check / run), 0 if unknown
  w = 0;
  if (isempty (G.winfo))
    return;
  endif
  k = find (G.winfo.ids == id, 1);
  if (! isempty (k) && port <= numel (G.winfo.widths{k}))
    w = G.winfo.widths{k}(port);
  endif
endfunction

function h = draw_link (G, ax, p1, p2, selected, w, fs)
  [X, Y] = gui_route (p1, p2);
  col = [0.15 0.15 0.15];
  lw = 1;
  if (selected)
    col = [0 0.45 0.85];
    lw = 2.2;
  endif
  if (w > 1)
    lw = lw + 0.8;               # vectors are drawn thicker
  endif
  h = NaN (1, 3);
  h(1) = line (X, Y, "parent", ax, "color", col, "linewidth", lw,
               "clipping", "on");
  h(2) = line (p2(1) - 3, p2(2), "parent", ax, "color", col,
               "linestyle", "none", "marker", ">", "markersize", 6,
               "markerfacecolor", col, "clipping", "on");
  if (w > 1)
    h(3) = text (p1(1) + 6, p1(2) - 6, sprintf ("%d", w), "parent", ax,
                 "fontsize", max (5, fs - 1), "color", [0.5 0.1 0.1],
                 "clipping", "on");
  endif
endfunction

function g = draw_block (G, ax, blk, def, g, selected, fs)
  x = blk.pos(1); y = blk.pos(2); w = blk.pos(3); h = blk.pos(4);
  if (isempty (def))
    face = [1 0.8 0.8];
    icon = {"?", blk.type};
  else
    face = [0.96 0.96 0.96];
    if (isfield (G.libcolor, def.library))
      face = G.libcolor.(def.library);
    endif
    icon = block_icon (def, blk);
  endif
  edge = [0.25 0.25 0.25];
  lw = 1;
  if (selected)
    edge = [0 0.45 0.85];
    lw = 2.5;
  endif
  g.box = patch ([x x+w x+w x], [y y y+h y+h], face, "parent", ax,
                 "edgecolor", edge, "linewidth", lw, "clipping", "on");
  g.icon = text (x + w/2, y + h/2, icon, "parent", ax,
                 "horizontalalignment", "center",
                 "verticalalignment", "middle", "fontsize", fs,
                 "interpreter", "none", "clipping", "on");
  g.name = text (x + w/2, y + h + 3, blk.name, "parent", ax,
                 "horizontalalignment", "center",
                 "verticalalignment", "top", "fontsize", max (5, fs - 1),
                 "interpreter", "none", "clipping", "on",
                 "color", [0.2 0.2 0.45]);
  if (rows (g.inxy) > 0)
    g.pin = line (g.inxy(:,1) - 3, g.inxy(:,2), "parent", ax,
                  "linestyle", "none", "marker", ">", "markersize", 5,
                  "color", [0.3 0.3 0.3], "clipping", "on");
  else
    g.pin = NaN;
  endif
  if (rows (g.outxy) > 0)
    g.pout = line (g.outxy(:,1) + 3, g.outxy(:,2), "parent", ax,
                   "linestyle", "none", "marker", ">", "markersize", 5,
                   "color", [0.3 0.3 0.3], "markerfacecolor", [0.3 0.3 0.3],
                   "clipping", "on");
  else
    g.pout = NaN;
  endif
endfunction

function icon = block_icon (def, blk)
  icon = def.icon;
  if (is_function_handle (icon))
    try
      icon = icon (peico_model_params (def, blk.params));
    catch
      icon = def.type;
    end_try_catch
  endif
  if (isempty (icon))
    icon = def.type;
  endif
  if (! iscell (icon))
    icon = {icon};
  endif
  for k = 1:numel (icon)
    s = icon{k};
    if (! ischar (s))
      s = num2str (s);
    endif
    if (numel (s) > 14)
      s = [s(1:12) ".."];
    endif
    icon{k} = s;
  endfor
endfunction
