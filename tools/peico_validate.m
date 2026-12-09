## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT
##
## peico_validate.m - numerical validation of Peico against reference
## results (analytic solutions and the "control" package).
##
##   >> pkg load peico          (or run tools/peico_dev_setup.m)
##   >> run ("D:/ProyectosSW/DynamicsSim/tools/peico_validate.m")
##
## Needs the "control" package:  pkg install -forge control
## Every check prints the maximum error over the whole simulation.

1;   # this file is a script that also defines local functions

function ok = pv_report (name, err, tol)
  ok = err <= tol;
  if (ok)
    st = "PASS";
  else
    st = "FAIL";
  endif
  printf ("  %s  %-52s max error %.3e (tol %.0e)\n", st, name, err, tol);
endfunction

## Exact response to an input that is constant between the samples of a
## uniform grid t (x(0) = 0).  lsim is not used for these cases because it
## interpolates the input linearly between samples (first order hold), so
## a jump in the input becomes a ramp over one interval.
function y = pv_lsim_zoh (sys, U, t)
  dt = t(2) - t(1);
  [Ad, Bd, Cd, Dd] = ssdata (c2d (ss (sys), dt, "zoh"));
  x = zeros (rows (Ad), 1);
  y = zeros (numel (t), rows (Cd));
  for k = 1:numel (t)
    uk = U(k,:).';
    y(k,:) = (Cd * x + Dd * uk).';
    x = Ad * x + Bd * uk;
  endfor
endfunction

function m = pv_add (m, varargin)
  m = peico_model_add (m, varargin{:});
endfunction

function m = pv_con (m, a, pa, b, pb)
  m = peico_model_connect (m, a, pa, b, pb);
endfunction

try
  pkg load control
catch
  error ("peico_validate: the control package is needed: pkg install -forge control");
end_try_catch
if (! exist ("peico_sim"))
  error ("peico_validate: load Peico first (pkg load peico or peico_dev_setup)");
endif

opt = {"workspace", false, "plot", false};
h = 1e-3;
res = [];
printf ("Peico numerical validation\n");

## 1. third order transfer function, step input, rk4 vs lsim ---------------
m = peico_model_new ();
m = pv_add (m, "Step", [0 0], "name", "u", "time", "0");
m = pv_add (m, "TransferFcn", [100 0], "name", "G", "num", "[2 1]", "den", "[1 3 3 1]");
m = pv_add (m, "ToWorkspace", [200 0], "name", "y", "variable", "y");
m = pv_con (m, "u", 1, "G", 1);
m = pv_con (m, "G", 1, "y", 1);
o = peico_sim (m, "tstop", 10, "solver", "rk4", "h", h, opt{:});
t = o.y.time;
yc = lsim (tf ([2 1], [1 3 3 1]), ones (size (t)), t);
res(end+1) = pv_report ("TF (2s+1)/(s+1)^3, step, rk4 vs lsim",
                     max (abs (o.y.data - yc)), 1e-8);

## 2. underdamped second order, rk4 vs lsim ---------------------------------
m = peico_model_set (m, "G", "num", "4", "den", "[1 0.4 4]");
o = peico_sim (m, "tstop", 20, "solver", "rk4", "h", h, opt{:});
t = o.y.time;
yc = lsim (tf (4, [1 0.4 4]), ones (size (t)), t);
res(end+1) = pv_report ("TF 4/(s^2+0.4s+4) (zeta = 0.1), rk4 vs lsim",
                     max (abs (o.y.data - yc)), 1e-8);

## 3. state space, two inputs, two outputs, D ~= 0 -------------------------
A = [0 1; -5 -2]; B = [1 0; 0 1]; C = eye (2); D = [0 0; 1 0];
m = peico_model_new ();
m = pv_add (m, "Step", [0 0], "name", "u1", "time", "0");
m = pv_add (m, "Step", [0 80], "name", "u2", "time", "1", "final", "2");
m = pv_add (m, "Mux", [100 0], "name", "mux", "inputs", "2");
m = pv_add (m, "StateSpace", [200 0], "name", "P", "A", mat2str (A),
         "B", mat2str (B), "C", mat2str (C), "D", mat2str (D), "x0", "[0; 0]");
m = pv_add (m, "ToWorkspace", [350 0], "name", "y", "variable", "y");
m = pv_con (m, "u1", 1, "mux", 1);
m = pv_con (m, "u2", 1, "mux", 2);
m = pv_con (m, "mux", 1, "P", 1);
m = pv_con (m, "P", 1, "y", 1);
o = peico_sim (m, "tstop", 8, "solver", "rk4", "h", h, opt{:});
t = o.y.time;
k = round (t / h);
U = [ones(size (t)), 2 * (k >= round (1 / h))];
yc = pv_lsim_zoh (ss (A, B, C, D), U, t);
res(end+1) = pv_report ("state space 2x2 with D, two inputs, rk4 vs c2d",
                     max (abs (o.y.data(:) - yc(:))), 1e-8);

## 4. discrete transfer function from c2d (zoh) vs exact samples ------------
Ts = 0.1;
[nd, dd] = tfdata (c2d (tf (1, [1 1]), Ts, "zoh"), "v");
m = peico_model_new ();
m = pv_add (m, "Step", [0 0], "name", "u", "time", "0");
m = pv_add (m, "DiscreteTF", [100 0], "name", "Gd", "num", mat2str (nd, 17),
         "den", mat2str (dd, 17), "Ts", num2str (Ts));
m = pv_add (m, "ToWorkspace", [200 0], "name", "y", "variable", "y");
m = pv_con (m, "u", 1, "Gd", 1);
m = pv_con (m, "Gd", 1, "y", 1);
o = peico_sim (m, "tstop", 5, "solver", "discrete", opt{:});
t = o.y.time;
res(end+1) = pv_report ("c2d(1/(s+1), zoh) step = 1 - exp(-kTs)",
                     max (abs (o.y.data - (1 - exp (-t)))), 1e-12);

## 5. hybrid: sampled sine (ZOH) into a continuous plant ---------------------
m = peico_model_new ();
m = pv_add (m, "Sine", [0 0], "name", "s", "frequency", "2");
m = pv_add (m, "ZeroOrderHold", [100 0], "name", "zoh", "Ts", "0.1");
m = pv_add (m, "TransferFcn", [200 0], "name", "G", "num", "1", "den", "[0.5 1]");
m = pv_add (m, "ToWorkspace", [300 0], "name", "y", "variable", "y");
m = pv_con (m, "s", 1, "zoh", 1);
m = pv_con (m, "zoh", 1, "G", 1);
m = pv_con (m, "G", 1, "y", 1);
o = peico_sim (m, "tstop", 6, "solver", "rk4", "h", h, opt{:});
t = o.y.time;
kh = floor (round (t / h) / round (0.1 / h));   # index of the last sample
uh = sin (2 * kh * 0.1);
yc = pv_lsim_zoh (tf (1, [0.5 1]), uh, t);
res(end+1) = pv_report ("hybrid ZOH(0.1) sine into 1/(0.5s+1), rk4 vs c2d",
                     max (abs (o.y.data - yc)), 1e-8);

## 6. PID loop (no saturation) vs feedback() --------------------------------
Kp = 3; Ki = 1.5; Kd = 2; N = 20;
m = peico_model_new ();
m = pv_add (m, "Step", [0 0], "name", "r", "time", "0");
m = pv_add (m, "Sum", [100 0], "name", "e", "signs", "+-");
m = pv_add (m, "PID", [200 0], "name", "pid", "Kp", Kp, "Ki", Ki, "Kd", Kd, "N", N);
m = pv_add (m, "TransferFcn", [300 0], "name", "G", "num", "1", "den", "[1 3 3 1]");
m = pv_add (m, "ToWorkspace", [400 0], "name", "y", "variable", "y");
m = pv_con (m, "r", 1, "e", 1);
m = pv_con (m, "e", 1, "pid", 1);
m = pv_con (m, "pid", 1, "G", 1);
m = pv_con (m, "G", 1, "e", 2);
m = pv_con (m, "G", 1, "y", 1);
o = peico_sim (m, "tstop", 20, "solver", "rk4", "h", h, opt{:});
t = o.y.time;
Cs = tf (Kp, 1) + tf (Ki, [1 0]) + tf ([Kd*N 0], [1 N]);
yc = lsim (feedback (Cs * tf (1, [1 3 3 1]), 1), ones (size (t)), t);
res(end+1) = pv_report ("PID loop on 1/(s+1)^3, rk4 vs feedback + lsim",
                     max (abs (o.y.data - yc)), 1e-6);

## 7. variable step: harmonic oscillator vs cos(t) over 50 s ----------------
m = peico_model_new ();
m = pv_add (m, "Integrator", [0 0], "name", "v", "x0", "0");
m = pv_add (m, "Integrator", [100 0], "name", "x", "x0", "1");
m = pv_add (m, "Gain", [200 0], "name", "k", "K", "-1");
m = pv_add (m, "ToWorkspace", [300 0], "name", "y", "variable", "y");
m = pv_con (m, "v", 1, "x", 1);
m = pv_con (m, "x", 1, "k", 1);
m = pv_con (m, "k", 1, "v", 1);
m = pv_con (m, "x", 1, "y", 1);
o = peico_sim (m, "tstop", 50, "solver", "rk45", "rtol", 1e-10, "atol", 1e-12, opt{:});
res(end+1) = pv_report ("x'' = -x, rk45 (rtol 1e-10) vs cos(t), 50 s",
                     max (abs (o.y.data - cos (o.y.time))), 1e-7);

## summary -------------------------------------------------------------------
printf ("\n%d of %d checks passed\n", sum (res), numel (res));
if (! all (res))
  error ("peico_validate: %d check(s) failed", sum (! res));
endif
