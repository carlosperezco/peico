## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{out} =} peico_sim (@var{model})
## @deftypefnx {} {@var{out} =} peico_sim (@var{file})
## @deftypefnx {} {@var{out} =} peico_sim (@dots{}, @var{option}, @var{value}, @dots{})
## Simulate a Peico model (struct or @file{.peico} file) without the editor.
##
## This is the central coordinator of the package: it compiles the model
## (@code{peico_compile}), runs the C++ engine and delivers the results:
## @itemize
## @item every @emph{To Workspace} block creates a variable in the base
## workspace with fields @code{time} and @code{data};
## @item every @emph{To Plot} block opens (or reuses) a figure.
## @end itemize
##
## Options:
## @table @code
## @item "plot"
## @code{true} (default) / @code{false}: draw the To Plot blocks.
## @item "workspace"
## @code{true} (default) / @code{false}: create the workspace variables.
## @item "tstop", "solver", "h", "rtol", "atol", "hmax"
## override the model settings for this run.
## @end table
##
## @var{out} has one field per sink (named after the variable or the
## block) plus @code{info} (elapsed time, number of states, ...).
##
## Solvers: @code{"rk45"} (Dormand-Prince, variable step, default),
## @code{"rk23"} (Bogacki-Shampine, variable step), @code{"rk4"},
## @code{"heun"}, @code{"euler"} (fixed step @code{h}) and
## @code{"discrete"} (only discrete blocks).
## @seealso{peico, peico_check, peico_model_new}
## @end deftypefn

function out = peico_sim (m, varargin)

  if (ischar (m))
    m = peico_load (m);
  endif

  opt.plot = true;
  opt.workspace = true;
  for k = 1:2:numel (varargin)
    key = lower (varargin{k});
    val = varargin{k+1};
    switch (key)
      case {"plot", "workspace"}
        opt.(key) = logical (val);
      case {"tstop", "solver", "h", "rtol", "atol", "hmax", "init"}
        m.settings.(key) = val;
      otherwise
        error ("peico_sim: unknown option '%s'", varargin{k});
    endswitch
  endfor

  C = peico_compile (m);
  t0 = tic ();
  R = __peico_sim__ (C);
  elapsed = toc (t0);

  out = struct ();
  rate = [];
  for i = 1:numel (C.post)
    p = C.post{i};
    if (isempty (p) || isempty (R.rec{i}))
      continue;
    endif
    rec = R.rec{i};
    val = struct ("time", rec.time, "data", rec.data, "block", C.name{i});
    switch (p.kind)
      case "workspace"
        if (opt.workspace)
          assignin ("base", p.name, val);
        endif
        out.(p.name) = val;
      case "plot"
        ttl = p.name;
        if (isempty (ttl))
          ttl = C.name{i};
        endif
        if (opt.plot)
          style = "auto";
          if (isfield (p, "style"))
            style = p.style;
          endif
          if (isempty (rate))
            rate = signal_rates (C);
          endif
          ## one entry per input: columns, style and default legend names
          L = C.links(C.links(:,3) == i, :);
          [~, o] = sort (L(:,4));
          L = L(o,:);
          col = 0;
          ins = struct ("cols", {}, "style", {}, "names", {});
          for k = 1:rows (L)
            src = L(k,1);
            w = R.widths{src}(L(k,2));
            st = style;
            if (strcmp (st, "auto"))
              if (any (rate(src) == "dk"))
                st = "stairs";
              else
                st = "line";
              endif
            endif
            nm = C.name{src};
            if (C.nout(src) > 1)
              nm = sprintf ("%s:%d", nm, L(k,2));
            endif
            if (w > 1)
              nms = arrayfun (@(j) sprintf ("%s(%d)", nm, j), 1:w,
                              "uniformoutput", false);
            else
              nms = {nm};
            endif
            ins(k) = struct ("cols", col + (1:w), "style", st, "names", {nms});
            col += w;
          endfor
          labels = {};
          if (isfield (p, "labels"))
            labels = p.labels;
          endif
          if (isempty (labels))
            labels = [ins.names];
          elseif (numel (labels) != col)
            warning ("peico: To Plot '%s': %d labels for %d signals; using block names",
                     C.name{i}, numel (labels), col);
            labels = [ins.names];
          endif
          ylab = "";
          if (isfield (p, "ylabel"))
            ylab = p.ylabel;
          endif
          draw (ttl, C.name{i}, rec, ins, labels, ylab);
        endif
        out.(valid_name (C.name{i})) = val;
    endswitch
  endfor

  out.info = struct ("elapsed", elapsed, "nblocks", numel (C.name),
                     "nstates", R.nstates, "solver", m.settings.solver,
                     "tstop", m.settings.tstop);

endfunction

## Rate of the signal leaving each block: "d" discrete (changes only at
## sample hits), "k" piecewise constant source (Constant, Step, Pulse),
## "c" continuous.  A block without memory (gain, sum, mux, ...) is
## discrete when its inputs are discrete or piecewise constant and at
## least one is discrete.  Signals "d" and "k" are drawn as stairs.
function r = signal_rates (C)
  nb = numel (C.kernel);
  memoryless = {"gain", "sum", "product", "mathfcn", "saturation", ...
                "deadzone", "mux", "demux", "selector", "switch", ...
                "relational", "minmax"};
  r = repmat ("u", 1, nb);
  for i = 1:nb
    if (C.Ts(i) > 0)
      r(i) = "d";
    elseif (any (strcmp (C.kernel{i}, {"const", "step", "pulse"})))
      r(i) = "k";
    elseif (! any (strcmp (C.kernel{i}, memoryless)))
      r(i) = "c";
    endif
  endfor
  changed = true;
  while (changed)
    changed = false;
    for i = find (r == "u")
      ri = r(C.links(C.links(:,3) == i, 1));
      if (any (ri == "c"))
        r(i) = "c";
      elseif (isempty (ri) || all (ri == "k"))
        r(i) = "k";
      elseif (all (ri == "d" | ri == "k"))
        r(i) = "d";
      else
        continue;          # some input still unknown
      endif
      changed = true;
    endfor
  endwhile
  r(r == "u") = "c";       # loops made only of memoryless blocks
endfunction

function draw (ttl, blockname, rec, ins, labels, ylab)
  tag = ["peico_plot:" blockname];
  f = findobj ("type", "figure", "tag", tag);
  if (isempty (f))
    f = figure ("tag", tag, "name", ttl, "numbertitle", "off");
  else
    f = f(1);
    figure (f);
    clf (f);
    set (f, "name", ttl);
  endif
  ax = gca ();
  hold (ax, "on");
  h = [];
  for k = 1:numel (ins)
    d = rec.data(:, ins(k).cols);
    switch (ins(k).style)
      case "stairs"
        hk = stairs (ax, rec.time, d, "linewidth", 1.2);
      case "stem"
        hk = stem (ax, rec.time, d, "filled");
      otherwise
        hk = plot (ax, rec.time, d, "linewidth", 1.2);
    endswitch
    h = [h; hk(:)];
  endfor
  hold (ax, "off");
  grid (ax, "on");
  box (ax, "on");
  xlabel (ax, "t [s]");
  if (! isempty (ylab))
    ylabel (ax, ylab, "interpreter", "none");
  endif
  title (ax, ttl, "interpreter", "none");
  if (numel (h) > 1)
    hl = legend (ax, h, labels, "location", "best");
    try
      set (hl, "interpreter", "none");
    end_try_catch
  endif
endfunction

function s = valid_name (s)
  s = regexprep (s, '[^A-Za-z0-9_]', '_');
  if (isempty (s) || ! isletter (s(1)))
    s = ["b_" s];
  endif
  s = s(1:min (end, namelengthmax ()));
endfunction

%!test
%! m = peico_model_new ();
%! [m, a] = peico_model_add (m, "Constant", [0 0], "value", "2");
%! [m, b] = peico_model_add (m, "Integrator", [100 0], "x0", "1");
%! [m, c] = peico_model_add (m, "ToWorkspace", [200 0], "variable", "peico_bist_y");
%! m = peico_model_connect (m, a, 1, b, 1);
%! m = peico_model_connect (m, b, 1, c, 1);
%! out = peico_sim (m, "tstop", 5, "solver", "rk4", "h", 0.01, "workspace", false);
%! assert (out.peico_bist_y.data(end), 11, 1e-9);
%! assert (out.peico_bist_y.time(end), 5, 1e-12);

%!test
%! ## first order lag with the variable step solver
%! m = peico_model_new ();
%! m = peico_model_add (m, "Step", [0 0], "name", "u", "time", "0");
%! m = peico_model_add (m, "TransferFcn", [100 0], "name", "G", "num", "1", "den", "[1 1]");
%! m = peico_model_add (m, "ToWorkspace", [200 0], "name", "y", "variable", "peico_bist_lag");
%! m = peico_model_connect (m, "u", 1, "G", 1);
%! m = peico_model_connect (m, "G", 1, "y", 1);
%! out = peico_sim (m, "tstop", 3, "rtol", 1e-8, "atol", 1e-10, "workspace", false);
%! assert (out.peico_bist_lag.data(end), 1 - exp (-3), 1e-6);

%!test
%! out = peico_sim (peico_example ("pid"), "plot", false, "workspace", false);
%! assert (abs (out.y_pid.data(end) - 1) < 0.02);
%! assert (max (abs (out.u_pid.data)) <= 4 + 1e-9);

%!test
%! out = peico_sim (peico_example ("observer"), "plot", false, "workspace", false);
%! x = out.x_obs.data(end,:);
%! assert (abs (x(1) - 1) < 0.02);
%! assert (abs (x(1) - x(3)) < 0.02);

%!test
%! out = peico_sim (peico_example ("discrete"), "plot", false, "workspace", false);
%! assert (abs (out.y_dig.data(end) - 1) < 0.02);
%! assert (max (abs (out.u_dig.data)) <= 3 + 1e-9);
%! assert (columns (out.Response.data), 2);
%! ## samples only at the sample times (0.2 s) and the step times
%! assert (all (abs (out.y_dig.time / 0.2 - round (out.y_dig.time / 0.2)) < 1e-9));
