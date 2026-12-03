## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_user ()
## Peico library: user defined blocks.
##
## @table @asis
## @item Octave function
## @code{y = f(t, u)} where @var{f} is any Octave function or anonymous
## function, e.g. @code{@@(t, u) [u(1)*u(2); sin(t)]}.  Convenient for
## prototypes; for speed write a C++ kernel (see
## @file{doc/ADDING_BLOCKS.md}).  Set @code{inputs} to 0 for a source.
## @end table
## @end deftypefn

function lib = peico_lib_user ()

  lib.id    = "user";
  lib.label = {"User defined", "Definidos por el usuario", "Definiti dall'utente"};
  lib.order = 90;
  lib.color = [0.95 0.95 0.95];

  b = {};

  b{end+1} = peico_block_def ("OctaveFunction",
    "label", {"Octave function y = f(t,u)", "Función de Octave y = f(t,u)", "Funzione Octave y = f(t,u)"},
    "icon", @(P) P.fcn,
    "nin", @(P) min (1, max (0, round (sc0 (peico_eval (P.inputs, 1))))),
    "size", [100 44],
    "params", {"fcn",         "@(t, u) u", {"Function of (t, u): name or anonymous function", "Función de (t, u): nombre o función anónima", "Funzione di (t, u): nome o funzione anonima"}, "str";
               "width",       "1",         {"Output width", "Ancho de la salida", "Larghezza dell'uscita"}, "num";
               "feedthrough", "1",         {"Output depends directly on u? (1 yes, 0 no)", "¿La salida depende directamente de u? (1 sí, 0 no)", "L'uscita dipende direttamente da u? (1 sì, 0 no)"}, "num";
               "inputs",      "1",         {"Has an input? (1 yes, 0 no)", "¿Tiene entrada? (1 sí, 0 no)", "Ha un ingresso? (1 sì, 0 no)"}, "num"},
    "compile", @fcn_compile);

  lib.blocks = [b{:}];

endfunction

function v = sc0 (x)
  if (isnumeric (x) && ! isempty (x))
    v = double (x(1));
  else
    v = 1;
  endif
endfunction

function s = fcn_compile (V, P)
  txt = strtrim (P.fcn);
  if (isempty (txt))
    error ("fcn is empty");
  elseif (txt(1) == "@")
    f = evalin ("base", txt);     # anonymous function (may use base variables)
  else
    f = str2func (txt);           # name of a function on the path
  endif
  if (! is_function_handle (f))
    error ("fcn must be a function name or a function handle");
  endif
  w = V.width;
  if (! isnumeric (w) || numel (w) != 1 || w < 1)
    error ("the output width must be an integer >= 1");
  endif
  s = struct ("kernel", "octfcn", "rp", [round(w) double(V.feedthrough != 0)],
              "fcn", f);
endfunction
