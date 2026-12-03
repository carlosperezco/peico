## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_control ()
## Peico library: control systems.
##
## @table @asis
## @item PID
## @code{u = sat(Kp e + Ki integral(e) + Kd N s/(s+N) e)} with
## back-calculation anti-windup (gain @code{Kb}) when the output saturates.
## @item Discrete PID
## Same structure, forward Euler discretization with sample time @code{Ts}.
## @item Luenberger observer
## Inputs: plant input @var{u} and measured output @var{y}.  Output: the
## estimated state @code{xhat' = (A - L C) xhat + B u + L y}.
## @item State feedback
## @code{u = -K x}.
## @item Lead-lag
## @code{K (s + z) / (s + p)}.
## @end table
## @end deftypefn

function lib = peico_lib_control ()

  lib.id    = "control";
  lib.label = {"Control", "Control", "Controllo"};
  lib.order = 60;
  lib.color = [0.92 0.98 0.98];

  pid = {"Kp",   "1",    {"Proportional gain Kp", "Ganancia proporcional Kp", "Guadagno proporzionale Kp"};
         "Ki",   "0",    {"Integral gain Ki", "Ganancia integral Ki", "Guadagno integrale Ki"};
         "Kd",   "0",    {"Derivative gain Kd", "Ganancia derivativa Kd", "Guadagno derivativo Kd"};
         "N",    "100",  {"Derivative filter coefficient N [rad/s]", "Coeficiente del filtro derivativo N [rad/s]", "Coefficiente del filtro derivativo N [rad/s]"};
         "umin", "-Inf", {"Output lower limit", "Límite inferior de la salida", "Limite inferiore dell'uscita"};
         "umax", "Inf",  {"Output upper limit", "Límite superior de la salida", "Limite superiore dell'uscita"};
         "Kb",   "0",    {"Anti-windup gain Kb (back-calculation, 0 = off)", "Ganancia anti-windup Kb (retrocálculo, 0 = apagado)", "Guadagno anti-windup Kb (back-calculation, 0 = spento)"};
         "xi0",  "0",    {"Initial value of the integral term", "Valor inicial del término integral", "Valore iniziale del termine integrale"}};

  b = {};

  b{end+1} = peico_block_def ("PID",
    "label", {"PID controller", "Controlador PID", "Controllore PID"},
    "icon", "PID",
    "params", pid,
    "compile", @(V, P) struct ("kernel", "pid", "rp", pid_rp (V)));

  b{end+1} = peico_block_def ("DiscretePID",
    "label", {"Discrete PID controller", "Controlador PID discreto", "Controllore PID discreto"},
    "icon", "PID(z)",
    "params", [pid; {"Ts", "0.01", {"Sample time [s]", "Tiempo de muestreo [s]", "Tempo di campionamento [s]"}}],
    "compile", @(V, P) struct ("kernel", "dpid", "rp", pid_rp (V), "Ts", pos (V.Ts)));

  b{end+1} = peico_block_def ("Observer",
    "label", {"Luenberger observer", "Observador de Luenberger", "Osservatore di Luenberger"},
    "icon", {"observer", "x^"},
    "nin", 2,
    "size", [90 60],
    "params", {"A",  "A",   {"Plant A (n x n)", "A de la planta (n x n)", "A dell'impianto (n x n)"};
               "B",  "B",   {"Plant B (n x m)", "B de la planta (n x m)", "B dell'impianto (n x m)"};
               "C",  "C",   {"Plant C (p x n)", "C de la planta (p x n)", "C dell'impianto (p x n)"};
               "D",  "0",   {"Plant D (p x m)", "D de la planta (p x m)", "D dell'impianto (p x m)"};
               "L",  "L",   {"Observer gain L (n x p)", "Ganancia del observador L (n x p)", "Guadagno dell'osservatore L (n x p)"};
               "x0", "0",   {"Initial estimate", "Estimación inicial", "Stima iniziale"}},
    "help", {"Input 1: plant input u. Input 2: measured output y. Output: estimated state.", ...
             "Entrada 1: entrada u de la planta. Entrada 2: salida medida y. Salida: estado estimado.", ...
             "Ingresso 1: ingresso u dell'impianto. Ingresso 2: uscita misurata y. Uscita: stato stimato."},
    "compile", @observer_compile);

  b{end+1} = peico_block_def ("StateFeedback",
    "label", {"State feedback u = -Kx", "Realimentación de estado u = -Kx", "Retroazione di stato u = -Kx"},
    "icon", "-K",
    "params", {"K", "K", {"Gain matrix K (m x n)", "Matriz de ganancia K (m x n)", "Matrice dei guadagni K (m x n)"}},
    "compile", @(V, P) gain_rp (-V.K));

  b{end+1} = peico_block_def ("LeadLag",
    "label", {"Lead-lag compensator", "Compensador de adelanto-atraso", "Compensatore anticipo-ritardo"},
    "icon", @(P) {[P.K "(s+" P.z ")"], "------", ["(s+" P.p ")"]},
    "size", [90 50],
    "params", {"K", "1", {"Gain K", "Ganancia K", "Guadagno K"};
               "z", "1", {"Zero at s = -z", "Cero en s = -z", "Zero in s = -z"};
               "p", "10", {"Pole at s = -p", "Polo en s = -p", "Polo in s = -p"}},
    "compile", @(V, P) struct ("kernel", "tf",
                               "rp", peico_pack_tf (sc (V.K) * [1 sc(V.z)], [1 sc(V.p)])));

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

function v = lim (x)
  v = sc (x);
  if (isinf (v))
    v = sign (v) * 1e300;
  endif
endfunction

function rp = pid_rp (V)
  rp = [sc(V.Kp) sc(V.Ki) sc(V.Kd) sc(V.N) lim(V.umin) lim(V.umax) ...
        sc(V.Kb) sc(V.xi0)];
endfunction

function s = gain_rp (K)
  K = double (K);
  Kt = K.';
  s = struct ("kernel", "gain", "rp", [rows(K) columns(K) Kt(:).']);
endfunction

function s = observer_compile (V, P)
  A = V.A; B = V.B; C = V.C; D = V.D; L = V.L;
  n = rows (A);
  if (isscalar (D) && D == 0)
    D = zeros (rows (C), columns (B));
  endif
  if (rows (L) != n || columns (L) != rows (C))
    error ("L must be %dx%d", n, rows (C));
  endif
  ## xhat' = (A - L C) xhat + (B - L D) u + L y ;  output: xhat
  Ao = A - L * C;
  Bo = [B - L * D, L];
  s = struct ("kernel", "ss",
              "rp", peico_pack_ss (Ao, Bo, eye (n), 0, V.x0));
endfunction
