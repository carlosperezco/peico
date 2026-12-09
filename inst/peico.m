## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {} peico ()
## @deftypefnx {} {} peico (@var{file})
## @deftypefnx {} {} peico (@var{model})
## @deftypefnx {} {@var{fig} =} peico (@dots{})
## @deftypefnx {} {@var{v} =} peico ("version")
## Open Peico – Dynamic Systems Simulator, the block diagram editor.
##
## Peico simulates dynamic systems (continuous, discrete or hybrid)
## described as block diagrams.  The editor only draws and edits the
## model; checking and simulation are done by the C++ engine through
## @code{peico_check} and @code{peico_sim}, which can also be used from
## scripts without any window.
##
## Mouse and keyboard:
## @itemize
## @item add a block: double click it in the library list;
## @item move: drag the block;
## @item connect: drag from an output port (right side) to an input port
## (left side); drag from an existing link to create a branch;
## @item parameters: double click the block;
## @item delete: select and press @key{Del};
## @item pan: drag on an empty area; zoom: mouse wheel, @key{+}/@key{-},
## @key{Home} to fit;
## @item run: @key{F5}; check dimensions and algebraic loops: @key{F6}.
## @end itemize
##
## Examples: @code{peico_example ("pid")}, @code{peico_example ("observer")},
## @code{peico_example ("discrete")}.
##
## Peico is a project of DonatellaTech (@url{https://donatellatech.com}),
## released under the MIT license.
## @seealso{peico_sim, peico_check, peico_model_new, peico_example, peico_lang}
## @end deftypefn

function varargout = peico (arg)

  if (nargin == 1 && ischar (arg) && strcmp (arg, "version"))
    varargout{1} = version_string ();
    return;
  endif

  file = "";
  if (nargin == 0)
    model = peico_model_new (peico_tr ("untitled"));
  elseif (ischar (arg))
    model = peico_load (arg);
    file = arg;
  elseif (isstruct (arg))
    model = arg;
  else
    print_usage ();
  endif

  fig = build (model, file, false, []);
  if (nargout)
    varargout{1} = fig;
  endif

endfunction

function v = version_string ()
  v = "0.1.0";
endfunction

## =====================================================================
## window
## =====================================================================

function fig = build (model, file, dirty, pos)

  if (isempty (pos))
    pos = [80 80 1150 720];
  endif
  fig = figure ("numbertitle", "off", "menubar", "none", "toolbar", "none",
                "units", "pixels", "position", pos,
                "color", [0.94 0.94 0.94], "integerhandle", "off",
                "handlevisibility", "callback", "tag", "peico_editor");

  G.fig = fig;
  G.model = model;
  G.file = file;
  G.dirty = dirty;
  G.sel = 0;
  G.sellink = 0;
  G.mode = "idle";
  G.drag = struct ();
  G.press = [0 0];
  G.gfx = [];
  G.lgfx = zeros (0, 3);
  G.temp = [];
  G.scale = 1;
  G.origin = [0 0];
  G.winfo = [];
  G.addcount = 0;
  G.libs = peico_libraries ();
  G.libcolor = lib_colors (G.libs);

  ## library browser
  panel = uipanel ("parent", fig, "units", "normalized",
                   "position", [0 0.045 0.2 0.955],
                   "title", peico_tr ("lib_title"));
  labels = arrayfun (@(L) peico_tr (L.label), G.libs, "uniformoutput", false);
  if (isempty (labels))
    labels = {"-"};
  endif
  G.libpop = uicontrol ("parent", panel, "style", "popupmenu",
                        "units", "normalized", "position", [0.03 0.93 0.94 0.05],
                        "string", labels, "value", 1,
                        "callback", @(h, e) on_lib (fig));
  G.blklist = uicontrol ("parent", panel, "style", "listbox",
                         "units", "normalized", "position", [0.03 0.40 0.94 0.52],
                         "string", {}, "callback", @(h, e) on_blklist (fig));
  G.addbtn = uicontrol ("parent", panel, "style", "pushbutton",
                        "units", "normalized", "position", [0.03 0.34 0.94 0.05],
                        "string", peico_tr ("btn_add"),
                        "callback", @(h, e) add_selected (fig));
  G.help = uicontrol ("parent", panel, "style", "edit", "max", 2, "min", 0,
                      "enable", "inactive", "horizontalalignment", "left",
                      "units", "normalized", "position", [0.03 0.01 0.94 0.32],
                      "string", "");

  ## canvas
  G.ax = axes ("parent", fig, "units", "normalized",
               "position", [0.205 0.05 0.79 0.945],
               "xtick", [], "ytick", [], "box", "on", "color", "w",
               "ydir", "reverse", "xlimmode", "manual", "ylimmode", "manual");

  G.status = uicontrol ("parent", fig, "style", "text", "units", "normalized",
                        "position", [0.005 0.003 0.99 0.037],
                        "horizontalalignment", "left",
                        "string", peico_tr ("st_ready"));

  build_menus (fig);

  set (fig, "windowbuttondownfcn",   @(h, e) on_down (fig),
            "windowbuttonmotionfcn", @(h, e) on_move (fig),
            "windowbuttonupfcn",     @(h, e) on_up (fig),
            "keypressfcn",           @(h, e) on_key (fig, e),
            "windowscrollwheelfcn",  @(h, e) on_wheel (fig, e),
            "closerequestfcn",       @(h, e) on_close (fig));
  try
    set (fig, "sizechangedfcn", @(h, e) on_resize (fig));
  catch
    set (fig, "resizefcn", @(h, e) on_resize (fig));
  end_try_catch

  setappdata (fig, "peico", G);
  on_lib (fig);
  G = getappdata (fig, "peico");
  drawnow ();
  G = fit_view (G);
  G = gui_draw (G);
  setappdata (fig, "peico", G);
  update_title (G);

endfunction

function C = lib_colors (libs)
  C = struct ();
  for k = 1:numel (libs)
    if (isvarname (libs(k).id))
      C.(libs(k).id) = libs(k).color;
    endif
  endfor
endfunction

function build_menus (fig)

  f = gui_menu (fig, peico_tr ("menu_file"));
  gui_menu (f, peico_tr ("menu_new"),    @(h, e) cmd_new (fig));
  gui_menu (f, peico_tr ("menu_open"),   @(h, e) cmd_open (fig));
  gui_menu (f, peico_tr ("menu_save"),   @(h, e) cmd_save (fig, false));
  gui_menu (f, peico_tr ("menu_saveas"), @(h, e) cmd_save (fig, true));
  ex = gui_menu (f, peico_tr ("menu_examples"));
  gui_menu (ex, peico_tr ("ex_pid"),      @(h, e) cmd_example (fig, "pid"));
  gui_menu (ex, peico_tr ("ex_observer"), @(h, e) cmd_example (fig, "observer"));
  gui_menu (ex, peico_tr ("ex_discrete"), @(h, e) cmd_example (fig, "discrete"));
  gui_menu (f, peico_tr ("menu_export"), @(h, e) cmd_export (fig));
  gui_menu (f, peico_tr ("menu_close"),  @(h, e) on_close (fig));

  e = gui_menu (fig, peico_tr ("menu_edit"));
  gui_menu (e, peico_tr ("menu_params"), @(h, ev) cmd_params (fig));
  gui_menu (e, peico_tr ("menu_rename"), @(h, ev) cmd_rename (fig));
  gui_menu (e, peico_tr ("menu_delete"), @(h, ev) cmd_delete (fig));
  gui_menu (e, peico_tr ("menu_init"),   @(h, ev) cmd_init (fig));

  s = gui_menu (fig, peico_tr ("menu_sim"));
  gui_menu (s, peico_tr ("menu_run"),      @(h, e) cmd_run (fig));
  gui_menu (s, peico_tr ("menu_check"),    @(h, e) cmd_check (fig));
  gui_menu (s, peico_tr ("menu_settings"), @(h, e) cmd_settings (fig));

  v = gui_menu (fig, peico_tr ("menu_view"));
  gui_menu (v, peico_tr ("menu_zoomin"),  @(h, e) cmd_zoom (fig, 1/1.25));
  gui_menu (v, peico_tr ("menu_zoomout"), @(h, e) cmd_zoom (fig, 1.25));
  gui_menu (v, peico_tr ("menu_fit"),     @(h, e) cmd_fit (fig));
  gui_menu (v, peico_tr ("menu_refresh"), @(h, e) cmd_refresh (fig));

  l = gui_menu (fig, peico_tr ("menu_lang"));
  gui_menu (l, "English",  @(h, e) cmd_lang (fig, "en"));
  gui_menu (l, "Español",  @(h, e) cmd_lang (fig, "es"));
  gui_menu (l, "Italiano", @(h, e) cmd_lang (fig, "it"));

  hm = gui_menu (fig, peico_tr ("menu_help"));
  gui_menu (hm, peico_tr ("menu_guide"),  @(h, e) gui_msg ("info", peico_tr ("guide_text"), "Peico"));
  gui_menu (hm, peico_tr ("menu_addlib"), @(h, e) cmd_doc ());
  gui_menu (hm, peico_tr ("menu_about"),
            @(h, e) gui_msg ("info", peico_tr ("about_text", version_string ()), "Peico"));

endfunction

## =====================================================================
## view: canvas units <-> pixels
## =====================================================================

function a = ax_pixels (G)
  fp = get (G.fig, "position");
  p = get (G.ax, "position");
  a = [p(1)*fp(3), p(2)*fp(4), p(3)*fp(3), p(4)*fp(4)];
endfunction

function apply_view (G)
  a = ax_pixels (G);
  set (G.ax, "xlim", G.origin(1) + [0, max(a(3), 1) * G.scale],
             "ylim", G.origin(2) + [0, max(a(4), 1) * G.scale]);
endfunction

function [p, inside] = mouse_pos (G)
  fp = get (G.fig, "currentpoint");
  a = ax_pixels (G);
  inside = fp(1) >= a(1) && fp(1) <= a(1) + a(3) ...
           && fp(2) >= a(2) && fp(2) <= a(2) + a(4);
  p = [G.origin(1) + (fp(1) - a(1)) * G.scale, ...
       G.origin(2) + (a(2) + a(4) - fp(2)) * G.scale];
endfunction

function G = fit_view (G)
  a = ax_pixels (G);
  if (isempty (G.model.blocks))
    G.scale = 1;
    G.origin = [0 0];
  else
    P = reshape ([G.model.blocks.pos], 4, []).';
    lo = [min(P(:,1)), min(P(:,2))] - 40;
    hi = [max(P(:,1) + P(:,3)), max(P(:,2) + P(:,4))] + [40 60];
    sz = hi - lo;
    G.scale = min (4, max (0.6, max (sz(1) / a(3), sz(2) / a(4))));
    c = (lo + hi) / 2;
    G.origin = c - a(3:4) * G.scale / 2;
  endif
  apply_view (G);
endfunction

function G = zoom_at (G, p, f)
  s = min (5, max (0.2, G.scale * f));
  G.origin = p - (p - G.origin) * (s / G.scale);
  G.scale = s;
  apply_view (G);
  G = gui_draw (G);           # font sizes follow the zoom
endfunction

## =====================================================================
## helpers
## =====================================================================

function status (G, msg)
  if (iscell (msg))
    msg = msg{1};
  endif
  nl = find (msg == "\n", 1);
  if (! isempty (nl))
    msg = msg(1:nl-1);
  endif
  set (G.status, "string", msg);
endfunction

function update_title (G)
  if (! isempty (G.file))
    [~, nm, ex] = fileparts (G.file);
    nm = [nm ex];
  else
    nm = G.model.name;
  endif
  star = "";
  if (G.dirty)
    star = " *";
  endif
  set (G.fig, "name", sprintf ("%s%s - Peico – Dynamic Systems Simulator", nm, star));
endfunction

function G = changed (G)
  ## the structure of the model changed: widths must be recomputed
  G.dirty = true;
  G.winfo = [];
  update_title (G);
endfunction

function highlight (G)
  for i = 1:numel (G.gfx)
    if (ishghandle (G.gfx(i).box))
      if (G.gfx(i).id == G.sel)
        set (G.gfx(i).box, "edgecolor", [0 0.45 0.85], "linewidth", 2.5);
      else
        set (G.gfx(i).box, "edgecolor", [0.25 0.25 0.25], "linewidth", 1);
      endif
    endif
  endfor
  for r = 1:rows (G.lgfx)
    if (ishghandle (G.lgfx(r,1)))
      if (r == G.sellink)
        c = [0 0.45 0.85];
      else
        c = [0.15 0.15 0.15];
      endif
      set (G.lgfx(r,1), "color", c);
      set (G.lgfx(r,2), "color", c, "markerfacecolor", c);
    endif
  endfor
endfunction

function G = start_link (G, id, port, p)
  i = find ([G.model.blocks.id] == id, 1);
  p1 = G.gfx(i).outxy(port,:);
  G.mode = "link";
  G.drag.src = [id port];
  G.drag.p1 = p1;
  G.temp = line ([p1(1) p(1)], [p1(2) p(2)], "parent", G.ax,
                 "color", [0 0.45 0.85], "linestyle", "--", "linewidth", 1.5);
  status (G, peico_tr ("st_link_hint"));
endfunction

## =====================================================================
## mouse
## =====================================================================

function on_down (fig)
  G = getappdata (fig, "peico");
  if (isempty (G))
    return;
  endif
  [p, inside] = mouse_pos (G);
  if (! inside)
    return;
  endif
  st = get (fig, "selectiontype");
  h = gui_hit (G, p);
  G.press = get (fig, "currentpoint");

  if (strcmp (st, "open"))                         # double click
    G.mode = "idle";
    setappdata (fig, "peico", G);
    if (h.idx > 0)
      cmd_params (fig, h.id);
    endif
    return;
  endif

  if (strcmp (st, "alt"))                          # right button: pan
    G.mode = "pan";
    G.drag.origin0 = G.origin;
    setappdata (fig, "peico", G);
    return;
  endif

  switch (h.kind)
    case "out"
      G.sel = h.id; G.sellink = 0;
      highlight (G);
      G = start_link (G, h.id, h.port, p);
    case "in"
      L = G.model.links;
      row = find (L(:,3) == h.id & L(:,4) == h.port, 1);
      if (! isempty (row))
        ## pick up the end of an existing link to re-wire it
        src = L(row, 1:2);
        G.model.links(row,:) = [];
        G.sellink = 0;
        G = changed (G);
        G = gui_draw (G);
        G = start_link (G, src(1), src(2), p);
      else
        G = begin_drag (G, h, p);
      endif
    case "block"
      G = begin_drag (G, h, p);
    case "link"
      G.sel = 0;
      G.sellink = h.row;
      highlight (G);
      G.mode = "linkpress";
      G.drag.row = h.row;
    otherwise
      G.sel = 0;
      G.sellink = 0;
      highlight (G);
      G.mode = "pan";
      G.drag.origin0 = G.origin;
  endswitch
  setappdata (fig, "peico", G);
endfunction

function G = begin_drag (G, h, p)
  G.sel = h.id;
  G.sellink = 0;
  highlight (G);
  G.mode = "drag";
  G.drag.idx = h.idx;
  G.drag.off = p - G.model.blocks(h.idx).pos(1:2);
endfunction

function on_move (fig)
  G = getappdata (fig, "peico");
  if (isempty (G) || strcmp (G.mode, "idle"))
    return;
  endif
  p = mouse_pos (G);
  switch (G.mode)
    case "drag"
      xy = round ((p - G.drag.off) / 5) * 5;          # 5-unit grid
      if (any (xy != G.model.blocks(G.drag.idx).pos(1:2)))
        G = gui_move (G, G.drag.idx, xy);
        if (! G.dirty)
          G.dirty = true;
          update_title (G);
        endif
      endif
    case "link"
      p1 = G.drag.p1;
      if (p(1) > p1(1) + 20)
        [X, Y] = gui_route (p1, p);
      else
        X = [p1(1) p(1)]; Y = [p1(2) p(2)];
      endif
      if (ishghandle (G.temp))
        set (G.temp, "xdata", X, "ydata", Y);
      endif
    case "pan"
      d = get (fig, "currentpoint") - G.press;
      G.origin = [G.drag.origin0(1) - d(1) * G.scale, ...
                  G.drag.origin0(2) + d(2) * G.scale];
      apply_view (G);
    case "linkpress"
      d = get (fig, "currentpoint") - G.press;
      if (norm (d) > 4 && G.drag.row <= rows (G.model.links))
        src = G.model.links(G.drag.row, 1:2);    # branch from this link
        G = start_link (G, src(1), src(2), p);
      endif
  endswitch
  setappdata (fig, "peico", G);
endfunction

function on_up (fig)
  G = getappdata (fig, "peico");
  if (isempty (G))
    return;
  endif
  if (strcmp (G.mode, "link"))
    if (ishghandle (G.temp))
      delete (G.temp);
    endif
    G.temp = [];
    p = mouse_pos (G);
    h = gui_hit (G, p);
    dst = [];
    if (strcmp (h.kind, "in"))
      dst = [h.id h.port];
    elseif (h.idx > 0)                             # dropped on a block
      [nin, ~] = peico_model_ports (G.model, h.idx);
      used = G.model.links(G.model.links(:,3) == h.id, 4);
      free = setdiff (1:nin, used);
      if (! isempty (free))
        dst = [h.id free(1)];
      elseif (nin > 0)
        status (G, peico_tr ("st_input_busy"));
      endif
    endif
    if (! isempty (dst))
      try
        G.model = peico_model_connect (G.model, G.drag.src(1), G.drag.src(2),
                                       dst(1), dst(2));
        G = changed (G);
        status (G, "");
      catch err
        if (strcmp (err.identifier, "peico:busy"))
          status (G, peico_tr ("st_input_busy"));
        else
          status (G, err.message);
        endif
      end_try_catch
    endif
    G = gui_draw (G);
  endif
  G.mode = "idle";
  setappdata (fig, "peico", G);
endfunction

function on_wheel (fig, evt)
  G = getappdata (fig, "peico");
  [p, inside] = mouse_pos (G);
  if (! inside)
    return;
  endif
  G = zoom_at (G, p, 1.15 ^ evt.VerticalScrollCount);
  setappdata (fig, "peico", G);
endfunction

function on_resize (fig)
  G = getappdata (fig, "peico");
  if (! isempty (G))
    apply_view (G);
  endif
endfunction

function on_key (fig, evt)
  k = lower (evt.Key);
  c = evt.Character;
  ctrl = any (strcmp (evt.Modifier, "control"));
  if (ctrl && strcmp (k, "s"))
    cmd_save (fig, false);
    return;
  endif
  if (any (strcmp (k, {"delete", "backspace"})))
    cmd_delete (fig);
  elseif (strcmp (k, "f5"))
    cmd_run (fig);
  elseif (strcmp (k, "f6"))
    cmd_check (fig);
  elseif (strcmp (k, "home"))
    cmd_fit (fig);
  elseif (any (strcmp (k, {"add", "plus"})) || isequal (c, "+"))
    cmd_zoom (fig, 1/1.25);
  elseif (any (strcmp (k, {"subtract", "minus", "hyphen"})) || isequal (c, "-"))
    cmd_zoom (fig, 1.25);
  elseif (any (strcmp (k, {"return", "enter"})))
    cmd_params (fig);
  elseif (strcmp (k, "escape"))
    G = getappdata (fig, "peico");
    if (ishghandle (G.temp))
      delete (G.temp);
    endif
    G.temp = [];
    G.mode = "idle";
    G.sel = 0;
    G.sellink = 0;
    highlight (G);
    setappdata (fig, "peico", G);
  endif
endfunction

## =====================================================================
## library browser
## =====================================================================

function on_lib (fig)
  G = getappdata (fig, "peico");
  if (isempty (G.libs))
    return;
  endif
  k = get (G.libpop, "value");
  B = G.libs(k).blocks;
  labels = arrayfun (@(b) peico_tr (b.label), B, "uniformoutput", false);
  set (G.blklist, "string", labels, "value", 1);
  show_help (G);
endfunction

function def = selected_def (G)
  def = [];
  if (isempty (G.libs))
    return;
  endif
  B = G.libs(get (G.libpop, "value")).blocks;
  v = get (G.blklist, "value");
  if (! isempty (v) && v >= 1 && v <= numel (B))
    def = B(v);
  endif
endfunction

function show_help (G)
  def = selected_def (G);
  if (isempty (def))
    set (G.help, "string", "");
    return;
  endif
  lines = {peico_tr(def.label), ""};
  h = peico_tr (def.help);
  if (! isempty (h))
    lines(end+1:end+2) = {h, ""};
  endif
  for k = 1:numel (def.params)
    pk = def.params(k);
    lines{end+1} = sprintf ("%s = %s", pk.name, pk.default);
    lines{end+1} = ["   " peico_tr(pk.desc)];
  endfor
  set (G.help, "string", lines);
endfunction

function on_blklist (fig)
  G = getappdata (fig, "peico");
  show_help (G);
  if (strcmp (get (fig, "selectiontype"), "open"))
    add_selected (fig);
  endif
endfunction

function add_selected (fig)
  G = getappdata (fig, "peico");
  def = selected_def (G);
  if (isempty (def))
    return;
  endif
  a = ax_pixels (G);
  c = G.origin + a(3:4) * G.scale / 2;
  off = 20 * mod (G.addcount, 6);
  G.addcount += 1;
  xy = round ((c - def.size / 2 + off) / 5) * 5;
  try
    [G.model, id] = peico_model_add (G.model, def.type, xy);
  catch err
    status (G, err.message);
    return;
  end_try_catch
  G.sel = id;
  G.sellink = 0;
  G = changed (G);
  G = gui_draw (G);
  status (G, peico_tr ("st_added", G.model.blocks(end).name));
  setappdata (fig, "peico", G);
endfunction

## =====================================================================
## commands
## =====================================================================

function cmd_params (fig, id)
  G = getappdata (fig, "peico");
  if (nargin < 2)
    id = G.sel;
  endif
  if (! id)
    return;
  endif
  i = find ([G.model.blocks.id] == id, 1);
  if (isempty (i))
    return;
  endif
  [m, chg] = gui_param_dialog (G.model, i);
  G = getappdata (fig, "peico");             # may have changed meanwhile
  if (chg)
    G.model = m;
    G = changed (G);
    G = gui_draw (G);
    setappdata (fig, "peico", G);
  endif
endfunction

function cmd_rename (fig)
  G = getappdata (fig, "peico");
  if (! G.sel)
    return;
  endif
  i = find ([G.model.blocks.id] == G.sel, 1);
  r = inputdlg ({peico_tr("dlg_name")}, peico_tr ("dlg_rename"), 1,
                {G.model.blocks(i).name});
  if (isempty (r))
    return;
  endif
  G = getappdata (fig, "peico");
  try
    G.model = peico_model_set (G.model, G.sel, "name", r{1});
  catch err
    gui_msg ("error", err.message, peico_tr ("err_title"));
    return;
  end_try_catch
  G = changed (G);
  G = gui_draw (G);
  setappdata (fig, "peico", G);
endfunction

function cmd_delete (fig)
  G = getappdata (fig, "peico");
  if (G.sel)
    G.model = peico_model_remove (G.model, G.sel);
    G.sel = 0;
  elseif (G.sellink && G.sellink <= rows (G.model.links))
    G.model = peico_model_disconnect (G.model, G.sellink);
    G.sellink = 0;
  else
    return;
  endif
  G = changed (G);
  G = gui_draw (G);
  setappdata (fig, "peico", G);
endfunction

function cmd_init (fig)
  G = getappdata (fig, "peico");
  r = inputdlg ({peico_tr("dlg_init_prompt")}, peico_tr ("dlg_init"),
                [12 80], {G.model.settings.init});
  if (isempty (r))
    return;
  endif
  code = r{1};
  if (rows (code) > 1)
    code = strjoin (cellfun (@strtrim, cellstr (code), "uniformoutput", false),
                    "\n");
  endif
  G = getappdata (fig, "peico");
  G.model.settings.init = code;
  G = changed (G);
  setappdata (fig, "peico", G);
endfunction

function cmd_settings (fig)
  G = getappdata (fig, "peico");
  [m, chg] = gui_settings_dialog (G.model);
  if (chg)
    G = getappdata (fig, "peico");
    G.model.settings = m.settings;
    G.dirty = true;
    update_title (G);
    setappdata (fig, "peico", G);
  endif
endfunction

function cmd_run (fig)
  G = getappdata (fig, "peico");
  status (G, peico_tr ("st_running"));
  drawnow ();
  try
    out = peico_sim (G.model);
    status (G, peico_tr ("st_done", out.info.elapsed, out.info.nblocks,
                         out.info.nstates));
  catch err
    report_error (fig, err);
  end_try_catch
endfunction

function cmd_check (fig)
  G = getappdata (fig, "peico");
  try
    info = peico_check (G.model);
    G.winfo = struct ("ids", info.ids, "widths", {info.widths});
    G = gui_draw (G);
    setappdata (fig, "peico", G);
    status (G, peico_tr ("st_check_ok", numel (info.ids), info.nstates));
  catch err
    report_error (fig, err);
  end_try_catch
endfunction

function report_error (fig, err)
  G = getappdata (fig, "peico");
  msg = err.message;
  status (G, msg);
  tok = regexp (msg, "Block '([^']+)'", "tokens", "once");
  if (isempty (tok))
    tok = regexp (msg, "block '([^']+)'", "tokens", "once");
  endif
  if (! isempty (tok) && ! isempty (G.model.blocks))
    i = find (strcmp ({G.model.blocks.name}, tok{1}), 1);
    if (! isempty (i))
      G.sel = G.model.blocks(i).id;
      G.sellink = 0;
      highlight (G);
      setappdata (fig, "peico", G);
    endif
  endif
  gui_msg ("error", msg, peico_tr ("err_title"));
endfunction

function cmd_zoom (fig, f)
  G = getappdata (fig, "peico");
  a = ax_pixels (G);
  c = G.origin + a(3:4) * G.scale / 2;
  G = zoom_at (G, c, f);
  setappdata (fig, "peico", G);
endfunction

function cmd_fit (fig)
  G = getappdata (fig, "peico");
  G = fit_view (G);
  G = gui_draw (G);
  setappdata (fig, "peico", G);
endfunction

function cmd_refresh (fig)
  G = getappdata (fig, "peico");
  G.libs = peico_libraries ("refresh");
  G.libcolor = lib_colors (G.libs);
  labels = arrayfun (@(L) peico_tr (L.label), G.libs, "uniformoutput", false);
  set (G.libpop, "string", labels, "value", 1);
  setappdata (fig, "peico", G);
  on_lib (fig);
  G = getappdata (fig, "peico");
  G = gui_draw (G);
  setappdata (fig, "peico", G);
endfunction

function ok = cmd_save (fig, ask)
  ok = false;
  G = getappdata (fig, "peico");
  file = G.file;
  if (ask || isempty (file))
    [f, d] = uiputfile ({"*.peico", "Peico model (*.peico)"},
                        peico_tr ("menu_saveas"), [G.model.name ".peico"]);
    if (isequal (f, 0))
      return;
    endif
    file = fullfile (d, f);
  endif
  try
    [~, nm] = fileparts (file);
    G.model.name = nm;
    file = peico_save (G.model, file);
  catch err
    gui_msg ("error", err.message, peico_tr ("err_title"));
    return;
  end_try_catch
  G.file = file;
  G.dirty = false;
  update_title (G);
  status (G, peico_tr ("st_saved", file));
  setappdata (fig, "peico", G);
  ok = true;
endfunction

function cmd_open (fig)
  [f, d] = uigetfile ({"*.peico", "Peico model (*.peico)"},
                      peico_tr ("menu_open"));
  if (isequal (f, 0))
    return;
  endif
  file = fullfile (d, f);
  try
    m = peico_load (file);
  catch err
    gui_msg ("error", err.message, peico_tr ("err_title"));
    return;
  end_try_catch
  open_model (fig, m, file);
endfunction

function cmd_new (fig)
  open_model (fig, peico_model_new (peico_tr ("untitled")), "");
endfunction

function cmd_example (fig, name)
  open_model (fig, peico_example (name), "");
endfunction

function open_model (fig, m, file)
  ## reuse this window if it is empty and unchanged, otherwise open another
  G = getappdata (fig, "peico");
  if (isempty (G.model.blocks) && ! G.dirty)
    G.model = m;
    G.file = file;
    G.dirty = false;
    G.sel = 0;
    G.sellink = 0;
    G.winfo = [];
    G = fit_view (G);
    G = gui_draw (G);
    update_title (G);
    if (! isempty (file))
      status (G, peico_tr ("st_opened", file));
    endif
    setappdata (fig, "peico", G);
  else
    build (m, file, false, []);
  endif
endfunction

function cmd_export (fig)
  G = getappdata (fig, "peico");
  assignin ("base", "peico_model", G.model);
  status (G, "peico_model");
endfunction

function cmd_lang (fig, code)
  peico_lang (code);
  G = getappdata (fig, "peico");
  pos = get (fig, "position");
  delete (fig);
  build (G.model, G.file, G.dirty, pos);
endfunction

function cmd_doc ()
  d = fileparts (mfilename ("fullpath"));
  f = fullfile (d, "doc", "ADDING_BLOCKS.md");
  if (! exist (f, "file"))
    f = fullfile (fileparts (d), "doc", "ADDING_BLOCKS.md");
  endif
  url = "https://github.com/carlosperezco/peico/blob/main/doc/ADDING_BLOCKS.md";
  web_b = peico_tr ("btn_browser");
  ed_b = peico_tr ("btn_editor");
  close_b = peico_tr ("btn_close");
  msg = peico_tr ("addlib_text", f);
  if (exist (f, "file"))
    a = questdlg (msg, peico_tr ("menu_addlib"), web_b, ed_b, close_b, web_b);
  else
    a = questdlg (msg, peico_tr ("menu_addlib"), web_b, close_b, web_b);
  endif
  try
    if (strcmp (a, web_b))
      web (url, "-browser");
    elseif (strcmp (a, ed_b))
      ## the guide opens in the Octave editor, in the main Octave window;
      ## the Peico window stays open behind it
      edit (f);
    endif
  catch err
    gui_msg ("error", err.message, peico_tr ("err_title"));
  end_try_catch
endfunction

function on_close (fig)
  G = getappdata (fig, "peico");
  if (! isempty (G) && G.dirty)
    yes = peico_tr ("yes"); no = peico_tr ("no"); cancel = peico_tr ("cancel");
    a = questdlg (peico_tr ("q_save"), "Peico", yes, no, cancel, yes);
    if (isempty (a) || strcmp (a, cancel))
      return;
    elseif (strcmp (a, yes))
      if (! cmd_save (fig, false))
        return;
      endif
    endif
  endif
  delete (fig);
endfunction
