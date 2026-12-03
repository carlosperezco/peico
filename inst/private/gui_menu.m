## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## h = gui_menu (parent, text, callback)
## Create a menu entry with the property names of current Octave versions
## ("Text"/"MenuSelectedFcn") and fall back to the old ones
## ("Label"/"Callback") on older versions.

function h = gui_menu (parent, txt, cb)

  if (nargin < 3 || isempty (cb))
    try
      h = uimenu (parent, "Text", txt);
    catch
      h = uimenu (parent, "label", txt);
    end_try_catch
    return;
  endif
  try
    h = uimenu (parent, "Text", txt, "MenuSelectedFcn", cb);
  catch
    h = uimenu (parent, "label", txt, "callback", cb);
  end_try_catch

endfunction
