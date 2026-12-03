## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{code} =} peico_lang ()
## @deftypefnx {} {} peico_lang (@var{code})
## Get or set the language of the Peico interface.
##
## @var{code} is @code{"en"} (English), @code{"es"} (Spanish) or
## @code{"it"} (Italian).  The choice is remembered between sessions.
## @seealso{peico, peico_tr}
## @end deftypefn

function out = peico_lang (code)

  codes = {"en", "es", "it"};
  if (nargin == 1)
    if (! any (strcmp (code, codes)))
      error ("peico_lang: language must be one of: %s", strjoin (codes, ", "));
    endif
    setpref ("peico", "lang", code);
    if (nargout)
      out = code;
    endif
    return;
  endif
  out = getpref ("peico", "lang", "en");
  if (! any (strcmp (out, codes)))
    out = "en";
  endif

endfunction
