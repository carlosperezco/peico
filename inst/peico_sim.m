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
          draw (ttl, C.name{i}, rec);
        endif
        out.(valid_name (C.name{i})) = val;
    endswitch
  endfor

  out.info = struct ("elapsed", elapsed, "nblocks", numel (C.name),
                     "nstates", R.nstates, "solver", m.settings.solver,
                     "tstop", m.settings.tstop);

endfunction

function draw (ttl, blockname, rec)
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
  plot (rec.time, rec.data, "linewidth", 1.2);
  grid on;
  xlabel ("t [s]");
  title (ttl, "interpreter", "none");
  w = columns (rec.data);
  if (w > 1)
    legend (arrayfun (@(k) sprintf ("u(%d)", k), 1:w, "uniformoutput", false),
            "location", "best");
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
