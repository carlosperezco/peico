## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{lib} =} peico_lib_electronics ()
## Peico library: basic electronic and electromechanical models.
##
## This library contains no C++ code at all: every block is built on top of
## an existing kernel (transfer function, state space, PID with limits).
## It is a good template for writing your own library in pure Octave.
##
## @table @asis
## @item RC low-pass
## Capacitor voltage of a series RC circuit: @code{1/(R C s + 1)}.
## @item RLC series
## Capacitor voltage of a series RLC circuit: @code{1/(L C s^2 + R C s + 1)}.
## @item DC motor
## Inputs: armature voltage @var{V} and load torque @var{TL}.  Output:
## @code{[speed (rad/s); current (A)]}.
## @code{L di/dt = V - R i - Ke w},  @code{J dw/dt = Kt i - b w - TL}.
## @item Inverting amplifier
## Ideal op-amp: @code{Vo = -(Rf/Rin) Vi}, limited to the supply rails.
## @end table
## @end deftypefn

function lib = peico_lib_electronics ()

  lib.id    = "electronics";
  lib.label = {"Electronics", "Electrónica", "Elettronica"};
  lib.order = 70;
  lib.color = [1.00 0.97 0.88];

  b = {};

  b{end+1} = peico_block_def ("RCLowPass",
    "label", {"RC low-pass filter", "Filtro pasa bajos RC", "Filtro passa basso RC"},
    "icon", {"R-C", "Vin -> Vc"},
    "params", {"R", "1e3",  {"Resistance [ohm]", "Resistencia [ohm]", "Resistenza [ohm]"};
               "C", "1e-6", {"Capacitance [F]", "Capacitancia [F]", "Capacità [F]"}},
    "compile", @(V, P) struct ("kernel", "tf",
                               "rp", peico_pack_tf (1, [pos(V.R) * pos(V.C) 1])));

  b{end+1} = peico_block_def ("RLCSeries",
    "label", {"RLC series circuit", "Circuito RLC serie", "Circuito RLC serie"},
    "icon", {"R-L-C", "Vin -> Vc"},
    "params", {"R", "10",   {"Resistance [ohm]", "Resistencia [ohm]", "Resistenza [ohm]"};
               "L", "1e-3", {"Inductance [H]", "Inductancia [H]", "Induttanza [H]"};
               "C", "1e-6", {"Capacitance [F]", "Capacitancia [F]", "Capacità [F]"}},
    "compile", @(V, P) struct ("kernel", "tf",
                               "rp", peico_pack_tf (1, [pos(V.L) * pos(V.C), ...
                                                         nonneg(V.R) * pos(V.C), 1])));

  b{end+1} = peico_block_def ("DCMotor",
    "label", {"DC motor", "Motor DC", "Motore DC"},
    "icon", {"DC motor", "[w; i]"},
    "nin", 2,
    "size", [80 60],
    "params", {"R",  "1",    {"Armature resistance R [ohm]", "Resistencia de armadura R [ohm]", "Resistenza d'armatura R [ohm]"};
               "L",  "0.5",  {"Armature inductance L [H]", "Inductancia de armadura L [H]", "Induttanza d'armatura L [H]"};
               "Kt", "0.01", {"Torque constant Kt [N m/A]", "Constante de par Kt [N m/A]", "Costante di coppia Kt [N m/A]"};
               "Ke", "0.01", {"Back-emf constant Ke [V s/rad]", "Constante de fuerza contraelectromotriz Ke [V s/rad]", "Costante di forza controelettromotrice Ke [V s/rad]"};
               "J",  "0.01", {"Rotor inertia J [kg m^2]", "Inercia del rotor J [kg m^2]", "Inerzia del rotore J [kg m^2]"};
               "b",  "0.1",  {"Viscous friction b [N m s]", "Fricción viscosa b [N m s]", "Attrito viscoso b [N m s]"}},
    "help", {"Inputs: voltage V and load torque TL. Output: [speed; current].", ...
             "Entradas: voltaje V y par de carga TL. Salida: [velocidad; corriente].", ...
             "Ingressi: tensione V e coppia di carico TL. Uscita: [velocità; corrente]."},
    "compile", @dcmotor_compile);

  b{end+1} = peico_block_def ("InvertingAmp",
    "label", {"Inverting amplifier (op-amp)", "Amplificador inversor (op-amp)", "Amplificatore invertente (op-amp)"},
    "icon", @(P) ["-" P.Rf "/" P.Rin],
    "params", {"Rin",  "1e3",  {"Input resistance Rin [ohm]", "Resistencia de entrada Rin [ohm]", "Resistenza d'ingresso Rin [ohm]"};
               "Rf",   "10e3", {"Feedback resistance Rf [ohm]", "Resistencia de realimentación Rf [ohm]", "Resistenza di retroazione Rf [ohm]"};
               "Vsat", "12",   {"Supply rail |Vsat| [V]", "Alimentación |Vsat| [V]", "Alimentazione |Vsat| [V]"}},
    "compile", @invamp_compile);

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
    error ("must be positive");
  endif
endfunction

function v = nonneg (x)
  v = sc (x);
  if (v < 0)
    error ("must not be negative");
  endif
endfunction

function s = dcmotor_compile (V, P)
  R = nonneg (V.R); L = pos (V.L); Kt = sc (V.Kt); Ke = sc (V.Ke);
  J = pos (V.J); b = nonneg (V.b);
  ## state x = [i; w], inputs [V; TL], outputs [w; i]
  A = [-R/L, -Ke/L; Kt/J, -b/J];
  B = [1/L, 0; 0, -1/J];
  C = [0 1; 1 0];
  s = struct ("kernel", "ss", "rp", peico_pack_ss (A, B, C, 0, [0; 0]));
endfunction

function s = invamp_compile (V, P)
  k = -pos (V.Rf) / pos (V.Rin);
  vs = pos (V.Vsat);
  ## PID kernel used as a saturated proportional gain
  s = struct ("kernel", "pid", "rp", [k 0 0 1 -vs vs 0 0]);
endfunction
