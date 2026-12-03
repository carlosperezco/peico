## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_sources ()
## Peico library: signal sources.
## @end deftypefn

function lib = peico_lib_sources ()

  lib.id    = "sources";
  lib.label = {"Sources", "Fuentes", "Sorgenti"};
  lib.order = 10;
  lib.color = [0.93 0.97 1.00];

  b = {};

  b{end+1} = peico_block_def ("Constant",
    "label", {"Constant", "Constante", "Costante"},
    "icon", @(P) P.value,
    "nin", 0, "nout", 1,
    "params", {"value", "1", {"Value (scalar or vector)", "Valor (escalar o vector)", "Valore (scalare o vettore)"}},
    "compile", @(V, P) struct ("kernel", "const", "rp", vec (V.value, "value")));

  b{end+1} = peico_block_def ("Step",
    "label", {"Step", "Escalón", "Gradino"},
    "icon", "_|",
    "nin", 0, "nout", 1,
    "params", {"time",    "1", {"Step time [s]", "Tiempo del escalón [s]", "Istante del gradino [s]"};
               "initial", "0", {"Initial value", "Valor inicial", "Valore iniziale"};
               "final",   "1", {"Final value", "Valor final", "Valore finale"}},
    "compile", @(V, P) struct ("kernel", "step",
                               "rp", [sc(V.time) sc(V.initial) sc(V.final)]));

  b{end+1} = peico_block_def ("Ramp",
    "label", {"Ramp", "Rampa", "Rampa"},
    "icon", "/",
    "nin", 0, "nout", 1,
    "params", {"slope",   "1", {"Slope", "Pendiente", "Pendenza"};
               "start",   "0", {"Start time [s]", "Tiempo de inicio [s]", "Istante iniziale [s]"};
               "initial", "0", {"Initial output", "Salida inicial", "Uscita iniziale"}},
    "compile", @(V, P) struct ("kernel", "ramp",
                               "rp", [sc(V.slope) sc(V.start) sc(V.initial)]));

  b{end+1} = peico_block_def ("Sine",
    "label", {"Sine wave", "Onda seno", "Onda sinusoidale"},
    "icon", "~",
    "nin", 0, "nout", 1,
    "params", {"amplitude", "1", {"Amplitude", "Amplitud", "Ampiezza"};
               "frequency", "1", {"Frequency [rad/s]", "Frecuencia [rad/s]", "Frequenza [rad/s]"};
               "phase",     "0", {"Phase [rad]", "Fase [rad]", "Fase [rad]"};
               "bias",      "0", {"Bias", "Desplazamiento", "Offset"}},
    "compile", @(V, P) struct ("kernel", "sine",
                               "rp", [sc(V.amplitude) sc(V.frequency) sc(V.phase) sc(V.bias)]));

  b{end+1} = peico_block_def ("Pulse",
    "label", {"Pulse generator", "Generador de pulsos", "Generatore di impulsi"},
    "icon", "_|-|_",
    "nin", 0, "nout", 1,
    "params", {"amplitude", "1",  {"Amplitude", "Amplitud", "Ampiezza"};
               "period",    "2",  {"Period [s]", "Periodo [s]", "Periodo [s]"};
               "duty",      "50", {"Pulse width [% of period]", "Ancho del pulso [% del periodo]", "Larghezza impulso [% del periodo]"};
               "delay",     "0",  {"Delay [s]", "Retardo [s]", "Ritardo [s]"}},
    "compile", @(V, P) struct ("kernel", "pulse",
                               "rp", [sc(V.amplitude) sc(V.period) sc(V.duty) sc(V.delay)]));

  b{end+1} = peico_block_def ("Clock",
    "label", {"Clock (time)", "Reloj (tiempo)", "Orologio (tempo)"},
    "icon", "t",
    "nin", 0, "nout", 1,
    "compile", @(V, P) struct ("kernel", "clock", "rp", []));

  b{end+1} = peico_block_def ("Noise",
    "label", {"Gaussian noise", "Ruido gaussiano", "Rumore gaussiano"},
    "icon", "N(m,s)",
    "nin", 0, "nout", 1,
    "params", {"mean", "0",    {"Mean", "Media", "Media"};
               "std",  "1",    {"Standard deviation", "Desviación estándar", "Deviazione standard"};
               "seed", "1",    {"Seed (integer > 0)", "Semilla (entero > 0)", "Seme (intero > 0)"};
               "Ts",   "0.01", {"Sample time [s]", "Tiempo de muestreo [s]", "Tempo di campionamento [s]"}},
    "compile", @(V, P) struct ("kernel", "noise",
                               "rp", [sc(V.mean) sc(V.std) round(sc(V.seed))],
                               "Ts", sc(V.Ts)));

  b{end+1} = peico_block_def ("FromWorkspace",
    "label", {"From workspace", "Desde workspace", "Da workspace"},
    "icon", @(P) P.data,
    "nin", 0, "nout", 1,
    "params", {"data", "[0 0; 10 1]", {"Matrix [t, u1, u2, ...] (first column: time)", "Matriz [t, u1, u2, ...] (primera columna: tiempo)", "Matrice [t, u1, u2, ...] (prima colonna: tempo)"}},
    "compile", @fromws_compile);

  lib.blocks = [b{:}];

endfunction

function v = sc (x)
  if (! isnumeric (x) && ! islogical (x) || numel (x) != 1)
    error ("must be a real scalar");
  endif
  v = double (real (x));
endfunction

function v = vec (x, name)
  if (! isnumeric (x) && ! islogical (x) || isempty (x) || ! isvector (x))
    error ("%s must be a non empty vector", name);
  endif
  v = double (x(:).');
endfunction

function s = fromws_compile (V, P)
  D = V.data;
  if (isstruct (D) && isfield (D, "time") && isfield (D, "data"))
    D = [D.time(:) D.data];          # output of a To Workspace block
  endif
  if (! isnumeric (D) || ndims (D) != 2 || columns (D) < 2 || rows (D) < 1)
    error ("data must be a matrix [t, u1, u2, ...]");
  endif
  n = rows (D);
  w = columns (D) - 1;
  Y = D(:, 2:end).';
  s = struct ("kernel", "fromws", "rp", [n w D(:,1).' Y(:).']);
endfunction
