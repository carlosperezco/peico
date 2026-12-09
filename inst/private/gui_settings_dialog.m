## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## [model, changed] = gui_settings_dialog (model)
## Choose the solver (approximation method of the continuous part) and the
## simulation parameters.

function [m, changed] = gui_settings_dialog (m)

  changed = false;
  S = m.settings;
  codes = {"rk45", "rk23", "rk4", "heun", "euler", "discrete"};
  labels = cellfun (@(c) peico_tr (["sv_" c]), codes, "uniformoutput", false);
  cur = find (strcmp (S.solver, codes), 1);
  if (isempty (cur))
    cur = 1;
  endif
  [sel, ok] = listdlg ("ListString", labels, "SelectionMode", "single",
                       "InitialValue", cur, "Name", peico_tr ("dlg_settings"),
                       "PromptString", peico_tr ("dlg_solver"),
                       "ListSize", [460 160]);
  if (! ok || isempty (sel))
    return;
  endif

  keys = {"tstop", "h", "rtol", "atol", "hmax"};
  prompts = cellfun (@(k) peico_tr (["s_" k]), keys, "uniformoutput", false);
  vals = cellfun (@(k) num2str (S.(k), 10), keys, "uniformoutput", false);
  res = inputdlg (prompts, peico_tr ("dlg_settings"), 1, vals);
  if (isempty (res))
    return;
  endif
  num = str2double (res);
  if (any (isnan (num)) || num(1) <= 0 || any (num(2:end) < 0))
    gui_msg ("error", peico_tr ("err_value"), peico_tr ("err_title"));
    return;
  endif
  S.solver = codes{sel};
  for k = 1:numel (keys)
    S.(keys{k}) = num(k);
  endfor
  m.settings = S;
  changed = true;

endfunction
