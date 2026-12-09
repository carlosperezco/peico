## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {} gui_msg (@var{kind}, @var{msg}, @var{title})
## Show a message box whose text is displayed literally (no TeX), so names
## such as @code{peico_lib_user} or @code{x_1} are not turned into
## subscripts.  Long lines are wrapped at word boundaries.  @var{kind} is
## @qcode{"error"} or @qcode{"info"}.
## @end deftypefn

function h = gui_msg (kind, msg, title)
  msg = wrap_text (msg, 72);
  opt = struct ("WindowStyle", "non-modal", "Interpreter", "none");
  try
    if (strcmp (kind, "error"))
      h = errordlg (msg, title, opt);
    else
      h = msgbox (msg, title, "none", opt);
    endif
  catch
    ## older Octave without the options structure
    if (strcmp (kind, "error"))
      h = errordlg (msg, title);
    else
      h = msgbox (msg, title);
    endif
  end_try_catch
endfunction

## Split the text at its newlines and wrap every line at width characters
## without breaking words.  Returns a cell array of lines.
function out = wrap_text (msg, width)
  if (iscell (msg))
    msg = strjoin (msg(:).', "\n");
  endif
  out = {};
  lines = strsplit (msg, "\n");
  for i = 1:numel (lines)
    words = strsplit (lines{i}, " ");
    cur = "";
    for k = 1:numel (words)
      w = words{k};
      if (isempty (cur))
        cur = w;
      elseif (numel (cur) + 1 + numel (w) <= width)
        cur = [cur " " w];
      else
        out{end+1} = cur;
        cur = w;
      endif
    endfor
    out{end+1} = cur;
  endfor
endfunction
