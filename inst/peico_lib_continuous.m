## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_continuous ()
## Peico library: continuous-time dynamic systems.
## @end deftypefn

function lib = peico_lib_continuous ()

  lib.id    = "continuous";
  lib.label = {"Continuous", "Continuo", "Continuo"};
  lib.order = 30;
  lib.color = [0.93 1.00 0.93];

  b = {};

  b{end+1} = peico_block_def ("Integrator",
    "label", {"Integrator", "Integrador", "Integratore"},
    "icon", "1/s",
    "params", {"x0",    "0",    {"Initial condition (scalar or vector)", "Condición inicial (escalar o vector)", "Condizione iniziale (scalare o vettore)"};
               "lower", "-Inf", {"Lower limit (saturation)", "Límite inferior (saturación)", "Limite inferiore (saturazione)"};
               "upper", "Inf",  {"Upper limit (saturation)", "Límite superior (saturación)", "Limite superiore (saturazione)"}},
    "compile", @(V, P) struct ("kernel", "integrator",
                               "rp", [lim(V.lower) lim(V.upper) vec(V.x0)]));

  b{end+1} = peico_block_def ("Derivative",
    "label", {"Derivative (filtered)", "Derivada (filtrada)", "Derivata (filtrata)"},
    "icon", "du/dt",
    "params", {"tau", "1e-3", {"Filter time constant tau: s/(tau s + 1)", "Constante de tiempo del filtro tau: s/(tau s + 1)", "Costante di tempo del filtro tau: s/(tau s + 1)"}},
    "compile", @(V, P) struct ("kernel", "derivative", "rp", sc (V.tau)));

  b{end+1} = peico_block_def ("TransferFcn",
    "label", {"Transfer function", "Función de transferencia", "Funzione di trasferimento"},
    "icon", @(P) {P.num, "------", P.den},
    "size", [90 50],
    "params", {"num", "1",     {"Numerator coefficients (descending powers of s)", "Coeficientes del numerador (potencias descendentes de s)", "Coefficienti del numeratore (potenze decrescenti di s)"};
               "den", "[1 1]", {"Denominator coefficients (descending powers of s)", "Coeficientes del denominador (potencias descendentes de s)", "Coefficienti del denominatore (potenze decrescenti di s)"}},
    "help", {"Applied to every element of the input vector.", "Se aplica a cada elemento del vector de entrada.", "Applicata a ogni elemento del vettore di ingresso."},
    "compile", @(V, P) struct ("kernel", "tf", "rp", peico_pack_tf (V.num, V.den)));

  b{end+1} = peico_block_def ("StateSpace",
    "label", {"State space", "Espacio de estados", "Spazio degli stati"},
    "icon", {"x' = Ax+Bu", "y = Cx+Du"},
    "size", [100 50],
    "params", {"A",  "-1", {"A matrix (n x n)", "Matriz A (n x n)", "Matrice A (n x n)"};
               "B",  "1",  {"B matrix (n x m)", "Matriz B (n x m)", "Matrice B (n x m)"};
               "C",  "1",  {"C matrix (p x n)", "Matriz C (p x n)", "Matrice C (p x n)"};
               "D",  "0",  {"D matrix (p x m)", "Matriz D (p x m)", "Matrice D (p x m)"};
               "x0", "0",  {"Initial state", "Estado inicial", "Stato iniziale"}},
    "compile", @(V, P) struct ("kernel", "ss",
                               "rp", peico_pack_ss (V.A, V.B, V.C, V.D, V.x0)));

  lib.blocks = [b{:}];

endfunction

function v = sc (x)
  if (! isnumeric (x) && ! islogical (x) || numel (x) != 1)
    error ("must be a real scalar");
  endif
  v = double (real (x));
endfunction

function v = lim (x)
  v = sc (x);
  if (isinf (v))
    v = sign (v) * 1e300;     # the engine works with finite limits
  endif
endfunction

function v = vec (x)
  if (! isnumeric (x) && ! islogical (x) || isempty (x) || ! isvector (x))
    error ("must be a non empty vector");
  endif
  v = double (x(:).');
endfunction
