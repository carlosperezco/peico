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
## Opens a figure with the signals against time.  It can have several
## inputs (parameter @code{inputs}); all of them are drawn in the same
## axes.  @code{labels} gives the legend entries separated by commas (empty:
## the names of the blocks that feed the inputs) and @code{ylabel} the
## label of the vertical axis, for example @qcode{"Voltage [V]"}.  The parameter
## @code{style} selects @qcode{"line"}, @qcode{"stairs"} or
## @qcode{"stem"}; with @qcode{"auto"} (default) discrete signals are drawn
## as stairs (their value is held between samples) and the rest as lines.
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
    "nin", @(P) plot_nin (P.inputs),
    "nout", 0,
    "size", [60 60],
    "params", [{"title", "", {"Figure title (empty: block name)", "Título de la figura (vacío: nombre del bloque)", "Titolo della figura (vuoto: nome del blocco)"}, "str"};
               {"inputs", "1", {"Number of inputs (drawn in the same axes)", "Número de entradas (en los mismos ejes)", "Numero di ingressi (negli stessi assi)"}, "num"};
               {"labels", "", {"Legend entries separated by commas (empty: names of the source blocks)", "Nombres de la leyenda separados por comas (vacío: nombres de los bloques de origen)", "Voci della legenda separate da virgole (vuoto: nomi dei blocchi di origine)"}, "str"};
               {"ylabel", "", {"Label of the vertical axis, e.g. Voltage [V]", "Etiqueta del eje vertical, ej. Voltaje [V]", "Etichetta dell'asse verticale, es. Tensione [V]"}, "str"};
               {"style", "auto", {"Style: auto, line, stairs or stem (auto: stairs for discrete signals)", "Estilo: auto, line, stairs o stem (auto: escalera para señales discretas)", "Stile: auto, line, stairs o stem (auto: gradini per segnali discreti)"}, "str"};
               [dec {"num"}]],
    "compile", @(V, P) struct ("kernel", "toplot", "rp", [], "ip", decim (V.decimation),
                               "post", struct ("kind", "plot", "name", P.title,
                                               "style", plot_style (P.style),
                                               "labels", {plot_labels(P.labels)},
                                               "ylabel", P.ylabel)));

  b{end+1} = peico_block_def ("Terminator",
    "label", {"Terminator", "Terminador", "Terminatore"},
    "icon", "T",
    "nout", 0,
    "size", [40 40],
    "compile", @(V, P) struct ("kernel", "terminator", "rp", []));

  lib.blocks = [b{:}];

endfunction

function n = plot_nin (s)
  v = peico_eval (s, 1);
  if (! isnumeric (v) || isempty (v) || ! (v(1) >= 1))
    n = 1;
  else
    n = round (double (v(1)));
  endif
endfunction

function c = plot_labels (s)
  if (isempty (strtrim (s)))
    c = {};
  else
    c = strtrim (strsplit (s, ","));
  endif
endfunction

function s = plot_style (s)
  s = lower (strtrim (s));
  if (isempty (s))
    s = "auto";
  endif
  if (! any (strcmp (s, {"auto", "line", "stairs", "stem"})))
    error ("the style must be auto, line, stairs or stem");
  endif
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
