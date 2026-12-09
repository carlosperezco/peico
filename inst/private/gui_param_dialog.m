## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## [model, changed] = gui_param_dialog (model, i)
## Dialog to edit the name and parameters of block index i.  The new
## values are validated by compiling the block alone; on error the user is
## told which parameter is wrong (the values are kept so they can fix it).

function [m, changed] = gui_param_dialog (m, i)

  changed = false;
  blk = m.blocks(i);
  def = peico_libraries ("find", blk.type);
  P = peico_model_params (def, blk.params);

  first = peico_tr ("dlg_name");
  hlp = peico_tr (def.help);
  if (! isempty (hlp))
    first = sprintf ("%s\n\n%s", hlp, first);
  endif
  prompts = {first};
  vals = {blk.name};
  for k = 1:numel (def.params)
    pk = def.params(k);
    prompts{end+1} = sprintf ("%s  -  %s", pk.name, peico_tr (pk.desc));
    vals{end+1} = P.(pk.name);
  endfor

  ttl = peico_tr ("dlg_params", peico_tr (def.label));
  res = inputdlg (prompts, ttl, 1, vals);
  if (isempty (res))
    return;
  endif

  old = m;
  try
    if (! strcmp (res{1}, blk.name))
      m = peico_model_set (m, blk.id, "name", res{1});
    endif
    args = {};
    for k = 1:numel (def.params)
      v = res{k+1};
      if (size (v, 1) > 1)
        v = strjoin (cellstr (v), " ");
      endif
      args(end+1:end+2) = {def.params(k).name, v};
    endfor
    if (! isempty (args))
      m = peico_model_set (m, blk.id, args{:});
    endif
  catch err
    gui_msg ("error", err.message, peico_tr ("err_title"));
    m = old;
    return;
  end_try_catch
  changed = true;

  ## validate this block alone (evaluates the parameters)
  t = peico_model_new ();
  t.settings.init = m.settings.init;
  t.blocks = m.blocks(peico_model_find (m, blk.id));
  try
    peico_compile (t);
  catch err
    gui_msg ("error", err.message, peico_tr ("err_title"));
  end_try_catch

endfunction
