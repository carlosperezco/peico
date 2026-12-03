## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_discrete ()
## Peico library: discrete-time systems.
##
## Every block has a sample time @code{Ts}.  At each sample hit the output
## is computed and then held until the next hit (zero-order hold), so
## discrete and continuous blocks can be mixed freely (hybrid systems).
## @end deftypefn

function lib = peico_lib_discrete ()

  lib.id    = "discrete";
  lib.label = {"Discrete", "Discreto", "Discreto"};
  lib.order = 40;
  lib.color = [0.97 0.93 1.00];

  ts = {"Ts", "0.1", {"Sample time [s]", "Tiempo de muestreo [s]", "Tempo di campionamento [s]"}};

  b = {};

  b{end+1} = peico_block_def ("UnitDelay",
    "label", {"Unit delay", "Retardo unitario", "Ritardo unitario"},
    "icon", "1/z",
    "params", [{"x0", "0", {"Initial output (scalar or vector)", "Salida inicial (escalar o vector)", "Uscita iniziale (scalare o vettore)"}}; ts],
    "compile", @(V, P) struct ("kernel", "unitdelay", "rp", vec (V.x0),
                               "Ts", pos (V.Ts)));

  b{end+1} = peico_block_def ("ZeroOrderHold",
    "label", {"Zero-order hold (sampler)", "Retenedor de orden cero (muestreador)", "Mantenitore di ordine zero (campionatore)"},
    "icon", "ZOH",
    "params", ts,
    "compile", @(V, P) struct ("kernel", "zoh", "rp", [], "Ts", pos (V.Ts)));

  b{end+1} = peico_block_def ("DiscreteTF",
    "label", {"Discrete transfer function", "Función de transferencia discreta", "Funzione di trasferimento discreta"},
    "icon", @(P) {P.num, "------", P.den},
    "size", [90 50],
    "params", [{"num", "1",        {"Numerator (descending powers of z)", "Numerador (potencias descendentes de z)", "Numeratore (potenze decrescenti di z)"};
                "den", "[1 -0.5]", {"Denominator (descending powers of z)", "Denominador (potencias descendentes de z)", "Denominatore (potenze decrescenti di z)"}}; ts],
    "compile", @(V, P) struct ("kernel", "dtf", "rp", peico_pack_tf (V.num, V.den),
                               "Ts", pos (V.Ts)));

  b{end+1} = peico_block_def ("DiscreteStateSpace",
    "label", {"Discrete state space", "Espacio de estados discreto", "Spazio degli stati discreto"},
    "icon", {"x+ = Ax+Bu", "y = Cx+Du"},
    "size", [100 50],
    "params", [{"A",  "0.5", {"A matrix (n x n)", "Matriz A (n x n)", "Matrice A (n x n)"};
                "B",  "1",   {"B matrix (n x m)", "Matriz B (n x m)", "Matrice B (n x m)"};
                "C",  "1",   {"C matrix (p x n)", "Matriz C (p x n)", "Matrice C (p x n)"};
                "D",  "0",   {"D matrix (p x m)", "Matriz D (p x m)", "Matrice D (p x m)"};
                "x0", "0",   {"Initial state", "Estado inicial", "Stato iniziale"}}; ts],
    "compile", @(V, P) struct ("kernel", "dss",
                               "rp", peico_pack_ss (V.A, V.B, V.C, V.D, V.x0),
                               "Ts", pos (V.Ts)));

  b{end+1} = peico_block_def ("DiscreteIntegrator",
    "label", {"Discrete integrator (forward Euler)", "Integrador discreto (Euler hacia adelante)", "Integratore discreto (Eulero in avanti)"},
    "icon", "KTs/(z-1)",
    "params", [{"K",  "1", {"Gain", "Ganancia", "Guadagno"};
                "x0", "0", {"Initial condition", "Condición inicial", "Condizione iniziale"}}; ts],
    "compile", @(V, P) struct ("kernel", "dintegrator", "rp", [sc(V.K) sc(V.x0)],
                               "Ts", pos (V.Ts)));

  lib.blocks = [b{:}];

endfunction

function v = sc (x)
  if (! isnumeric (x) && ! islogical (x) || numel (x) != 1)
    error ("must be a real scalar");
  endif
  v = double (real (x));
endfunction

function v = pos (x)
  v = sc (x);
  if (! (v > 0))
    error ("the sample time must be positive");
  endif
endfunction

function v = vec (x)
  if (! isnumeric (x) && ! islogical (x) || isempty (x) || ! isvector (x))
    error ("must be a non empty vector");
  endif
  v = double (x(:).');
endfunction
