## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_sinks ()
## Peico library: sinks (where signals end).
##
## @table @asis
## @item To Workspace
## After the simulation a variable is created in the base workspace with
## the fields @code{time} (column) and @code{data} (one row per time, one
## column per element of the signal).
## @item To Plot
## Opens a figure with the signal against time.
## @end table
## @end deftypefn

function lib = peico_lib_sinks ()

  lib.id    = "sinks";
  lib.label = {"Sinks", "Sumideros", "Pozzi"};
  lib.order = 50;
  lib.color = [1.00 0.94 0.93];

  dec = {"decimation", "1", {"Keep 1 of every N samples", "Guardar 1 de cada N muestras", "Conserva 1 campione ogni N"}};

  b = {};

  b{end+1} = peico_block_def ("ToWorkspace",
    "label", {"To workspace", "Al workspace", "Al workspace"},
    "icon", @(P) P.variable,
    "nout", 0,
    "size", [80 40],
    "params", [{"variable", "simout", {"Variable name", "Nombre de la variable", "Nome della variabile"}, "str"};
               [dec {"num"}]],
    "compile", @toworkspace_compile);

  b{end+1} = peico_block_def ("ToPlot",
    "label", {"To plot (scope)", "A gráfica (osciloscopio)", "Al grafico (oscilloscopio)"},
    "icon", "plot",
    "nout", 0,
    "size", [60 50],
    "params", [{"title", "", {"Figure title (empty: block name)", "Título de la figura (vacío: nombre del bloque)", "Titolo della figura (vuoto: nome del blocco)"}, "str"};
               [dec {"num"}]],
    "compile", @(V, P) struct ("kernel", "toplot", "rp", [], "ip", decim (V.decimation),
                               "post", struct ("kind", "plot", "name", P.title)));

  b{end+1} = peico_block_def ("Terminator",
    "label", {"Terminator", "Terminador", "Terminatore"},
    "icon", "T",
    "nout", 0,
    "size", [40 40],
    "compile", @(V, P) struct ("kernel", "terminator", "rp", []));

  lib.blocks = [b{:}];

endfunction

function d = decim (x)
  if (! isnumeric (x) || numel (x) != 1 || x < 1)
    error ("the decimation must be an integer >= 1");
  endif
  d = round (double (x));
endfunction

function s = toworkspace_compile (V, P)
  name = strtrim (P.variable);
  if (! isvarname (name))
    error ("'%s' is not a valid variable name", name);
  endif
  s = struct ("kernel", "toworkspace", "rp", [], "ip", decim (V.decimation),
              "post", struct ("kind", "workspace", "name", name));
endfunction
