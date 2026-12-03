## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_math ()
## Peico library: math operations and signal routing.
## @end deftypefn

function lib = peico_lib_math ()

  lib.id    = "math";
  lib.label = {"Math and routing", "Matemáticas y enrutamiento", "Matematica e instradamento"};
  lib.order = 20;
  lib.color = [1.00 0.98 0.92];

  b = {};

  b{end+1} = peico_block_def ("Gain",
    "label", {"Gain", "Ganancia", "Guadagno"},
    "icon", @(P) P.K,
    "params", {"K", "1", {"Gain: scalar (element-wise) or matrix (y = K*u)", "Ganancia: escalar (elemento a elemento) o matriz (y = K*u)", "Guadagno: scalare (elemento per elemento) o matrice (y = K*u)"}},
    "compile", @gain_compile);

  b{end+1} = peico_block_def ("Sum",
    "label", {"Sum", "Suma", "Somma"},
    "icon", "+",
    "nin", @(P) max (1, numel (signs_of (P.signs))),
    "size", [44 44],
    "params", {"signs", "+-", {"Signs, one per input (e.g. +-+)", "Signos, uno por entrada (ej. +-+)", "Segni, uno per ingresso (es. +-+)"}, "str"},
    "compile", @(V, P) struct ("kernel", "sum", "rp", [],
                               "ip", 1 - 2 * (signs_of (P.signs) == "-")));

  b{end+1} = peico_block_def ("Product",
    "label", {"Product", "Producto", "Prodotto"},
    "icon", "x",
    "nin", @(P) max (1, numel (ops_of (P.ops))),
    "size", [44 44],
    "params", {"ops", "**", {"Operations, one per input: * multiply, / divide", "Operaciones, una por entrada: * multiplicar, / dividir", "Operazioni, una per ingresso: * moltiplica, / dividi"}, "str"},
    "compile", @(V, P) struct ("kernel", "product", "rp", [],
                               "ip", 1 - 2 * (ops_of (P.ops) == "/")));

  b{end+1} = peico_block_def ("MathFunction",
    "label", {"Math function", "Función matemática", "Funzione matematica"},
    "icon", @(P) P.fcn,
    "params", {"fcn", "sin", {"abs sin cos tan exp log log10 sqrt square reciprocal tanh atan asin acos sign negate floor ceil round", "abs sin cos tan exp log log10 sqrt square reciprocal tanh atan asin acos sign negate floor ceil round", "abs sin cos tan exp log log10 sqrt square reciprocal tanh atan asin acos sign negate floor ceil round"}, "str"},
    "compile", @mathfcn_compile);

  b{end+1} = peico_block_def ("Abs",
    "label", {"Absolute value", "Valor absoluto", "Valore assoluto"},
    "icon", "|u|",
    "size", [50 40],
    "compile", @(V, P) struct ("kernel", "mathfcn", "rp", [], "ip", 0));

  b{end+1} = peico_block_def ("Saturation",
    "label", {"Saturation", "Saturación", "Saturazione"},
    "icon", "_/-",
    "params", {"lower", "-1", {"Lower limit", "Límite inferior", "Limite inferiore"};
               "upper", "1",  {"Upper limit", "Límite superior", "Limite superiore"}},
    "compile", @(V, P) struct ("kernel", "saturation", "rp", [sc(V.lower) sc(V.upper)]));

  b{end+1} = peico_block_def ("DeadZone",
    "label", {"Dead zone", "Zona muerta", "Zona morta"},
    "icon", "_/",
    "params", {"lower", "-0.5", {"Start of dead zone", "Inicio de la zona muerta", "Inizio della zona morta"};
               "upper", "0.5",  {"End of dead zone", "Fin de la zona muerta", "Fine della zona morta"}},
    "compile", @(V, P) struct ("kernel", "deadzone", "rp", [sc(V.lower) sc(V.upper)]));

  b{end+1} = peico_block_def ("Mux",
    "label", {"Mux (join into a vector)", "Mux (unir en un vector)", "Mux (unisci in un vettore)"},
    "icon", "Mux",
    "nin", @(P) max (1, round (sc0 (peico_eval (P.inputs, 2)))),
    "size", [36 70],
    "params", {"inputs", "2", {"Number of inputs", "Número de entradas", "Numero di ingressi"}},
    "compile", @(V, P) struct ("kernel", "mux", "rp", []));

  b{end+1} = peico_block_def ("Demux",
    "label", {"Demux (split a vector)", "Demux (separar un vector)", "Demux (separa un vettore)"},
    "icon", "Demux",
    "nout", @(P) demux_n (peico_eval (P.outputs, 2)),
    "size", [36 70],
    "params", {"outputs", "2", {"Number of outputs (equal split) or vector of widths, e.g. [2 1]", "Número de salidas (partes iguales) o vector de anchos, ej. [2 1]", "Numero di uscite (parti uguali) o vettore di larghezze, es. [2 1]"}},
    "compile", @demux_compile);

  b{end+1} = peico_block_def ("Selector",
    "label", {"Selector (pick elements)", "Selector (tomar elementos)", "Selettore (scegli elementi)"},
    "icon", @(P) ["u(" P.indices ")"],
    "params", {"indices", "1", {"Indices of the elements, e.g. [1 3]", "Índices de los elementos, ej. [1 3]", "Indici degli elementi, es. [1 3]"}},
    "compile", @(V, P) struct ("kernel", "selector", "rp", [],
                               "ip", round (double (V.indices(:).'))));

  b{end+1} = peico_block_def ("Switch",
    "label", {"Switch", "Conmutador", "Commutatore"},
    "icon", "sw",
    "nin", 3,
    "size", [50 60],
    "params", {"threshold", "0", {"Pass input 1 when input 2 >= threshold, otherwise input 3", "Pasa la entrada 1 si entrada 2 >= umbral, si no la entrada 3", "Passa l'ingresso 1 se ingresso 2 >= soglia, altrimenti l'ingresso 3"}},
    "compile", @(V, P) struct ("kernel", "switch", "rp", sc (V.threshold)));

  b{end+1} = peico_block_def ("Relational",
    "label", {"Relational operator", "Operador relacional", "Operatore relazionale"},
    "icon", @(P) P.op,
    "nin", 2,
    "size", [50 44],
    "params", {"op", "<", {"Operator: == ~= < <= > >=", "Operador: == ~= < <= > >=", "Operatore: == ~= < <= > >="}, "str"},
    "compile", @relop_compile);

  b{end+1} = peico_block_def ("MinMax",
    "label", {"Min / Max", "Mín / Máx", "Min / Max"},
    "icon", @(P) P.fcn,
    "nin", @(P) max (1, round (sc0 (peico_eval (P.inputs, 1)))),
    "size", [50 50],
    "params", {"fcn",    "max", {"min or max", "min o max", "min o max"}, "str";
               "inputs", "1",   {"Inputs (1: over the elements of the vector)", "Entradas (1: sobre los elementos del vector)", "Ingressi (1: sugli elementi del vettore)"}, "num"},
    "compile", @(V, P) struct ("kernel", "minmax", "rp", [],
                               "ip", double (strcmpi (strtrim (P.fcn), "max"))));

  lib.blocks = [b{:}];

endfunction

function s = signs_of (str)
  s = str(str == "+" | str == "-");
endfunction

function s = ops_of (str)
  s = str(str == "*" | str == "/");
endfunction

function v = sc (x)
  if (! isnumeric (x) && ! islogical (x) || numel (x) != 1)
    error ("must be a real scalar");
  endif
  v = double (real (x));
endfunction

function v = sc0 (x)
  ## tolerant scalar for port counts
  if (isnumeric (x) && ! isempty (x))
    v = double (x(1));
  else
    v = 1;
  endif
endfunction

function n = demux_n (x)
  if (! isnumeric (x) || isempty (x))
    n = 2;
  elseif (numel (x) == 1)
    n = max (1, round (x));
  else
    n = numel (x);
  endif
endfunction

function s = gain_compile (V, P)
  K = V.K;
  if (! isnumeric (K) && ! islogical (K) || isempty (K) || ndims (K) != 2)
    error ("K must be a scalar or a matrix");
  endif
  K = double (real (K));
  Kt = K.';
  s = struct ("kernel", "gain", "rp", [rows(K) columns(K) Kt(:).']);
endfunction

function s = mathfcn_compile (V, P)
  names = {"abs", "sin", "cos", "tan", "exp", "log", "sqrt", "square", ...
           "reciprocal", "tanh", "atan", "sign", "negate", "log10", "asin", ...
           "acos", "floor", "ceil", "round"};
  k = find (strcmpi (strtrim (P.fcn), names));
  if (isempty (k))
    error ("unknown function '%s'; use one of: %s", P.fcn, strjoin (names, " "));
  endif
  s = struct ("kernel", "mathfcn", "rp", [], "ip", k - 1);
endfunction

function s = demux_compile (V, P)
  x = V.outputs;
  if (numel (x) == 1)
    ip = zeros (1, max (1, round (x)));
  else
    ip = round (double (x(:).'));
  endif
  s = struct ("kernel", "demux", "rp", [], "ip", ip);
endfunction

function s = relop_compile (V, P)
  ops = {"==", "~=", "<", "<=", ">", ">="};
  op = strtrim (P.op);
  if (strcmp (op, "!="))
    op = "~=";
  endif
  k = find (strcmp (op, ops));
  if (isempty (k))
    error ("unknown operator '%s'", P.op);
  endif
  s = struct ("kernel", "relational", "rp", [], "ip", k - 1);
endfunction
