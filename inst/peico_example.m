## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {} peico_example (@var{name})
## @deftypefnx {} {@var{model} =} peico_example (@var{name})
## Open (or return) one of the example models of Peico.
##
## @table @code
## @item "pid"
## PID control of the third order plant @code{1/(s+1)^3}: reference step
## at t = 1 s, load disturbance at t = 15 s, actuator limits with
## anti-windup.  Plots reference and output; saves @code{y_pid} and
## @code{u_pid} in the workspace.
## @item "observer"
## State feedback with a Luenberger observer for a mass-spring-damper
## system.  The measurement has Gaussian noise (a discrete block), so the
## model is hybrid.  Gains are computed by pole placement in the model
## variables (@code{peico_acker}).  Plots the true and estimated states.
## @item "discrete"
## Digital control loop simulated with the @code{discrete} solver: the
## plant @code{1/(s+1)^2} discretized with a zero-order hold (sample time
## 0.2 s), a discrete PID with output limits and anti-windup, a reference
## step and a load disturbance.  Discrete signals are drawn as stairs.
## Saves @code{y_dig} and @code{u_dig} in the workspace.
## @end table
##
## Without output argument the model is opened in the editor.  The source
## of this function shows how to build models from a script.
## @seealso{peico, peico_sim}
## @end deftypefn

function out = peico_example (name)

  if (nargin < 1)
    name = "pid";
  endif

  switch (lower (name))
    case "pid"
      m = example_pid ();
    case {"observer", "state", "statespace"}
      m = example_observer ();
    case {"discrete", "digital"}
      m = example_discrete ();
    otherwise
      error ("peico_example: unknown example '%s' (use 'pid', 'observer' or 'discrete')",
             name);
  endswitch

  if (nargout)
    out = m;
  else
    peico (m);
  endif

endfunction

function m = example_pid ()

  m = peico_model_new ("example_pid");
  m.settings.init = strjoin ({ ...
    "% PID gains and plant (edit them and run again)", ...
    "Kp = 3; Ki = 1.5; Kd = 2; N = 20;", ...
    "umax = 4;                    % actuator limit", ...
    "plant_num = 1;", ...
    "plant_den = [1 3 3 1];       % 1/(s+1)^3"}, "\n");
  m.settings.tstop = 30;
  m.settings.solver = "rk45";

  m = peico_model_add (m, "Step", [30 95], "name", "Reference",
                       "time", "1", "final", "1");
  m = peico_model_add (m, "Sum", [150 95], "name", "Error", "signs", "+-");
  m = peico_model_add (m, "PID", [240 95], "name", "PID",
                       "Kp", "Kp", "Ki", "Ki", "Kd", "Kd", "N", "N",
                       "umin", "-umax", "umax", "umax", "Kb", "1");
  m = peico_model_add (m, "Sum", [370 95], "name", "PlantInput", "signs", "++");
  m = peico_model_add (m, "Step", [250 200], "name", "Disturbance",
                       "time", "15", "final", "-0.5");
  m = peico_model_add (m, "TransferFcn", [470 92], "name", "Plant",
                       "num", "plant_num", "den", "plant_den");
  m = peico_model_add (m, "ToPlot", [640 60], "name", "Response",
                       "title", "Reference and output", "inputs", "2",
                       "labels", "reference, output", "ylabel", "y");
  m = peico_model_add (m, "ToWorkspace", [620 200], "name", "SaveY",
                       "variable", "y_pid");
  m = peico_model_add (m, "ToWorkspace", [370 290], "name", "SaveU",
                       "variable", "u_pid");

  m = peico_model_connect (m, "Reference", 1, "Error", 1);
  m = peico_model_connect (m, "Error", 1, "PID", 1);
  m = peico_model_connect (m, "PID", 1, "PlantInput", 1);
  m = peico_model_connect (m, "Disturbance", 1, "PlantInput", 2);
  m = peico_model_connect (m, "PlantInput", 1, "Plant", 1);
  m = peico_model_connect (m, "Plant", 1, "Error", 2);
  m = peico_model_connect (m, "Reference", 1, "Response", 1);
  m = peico_model_connect (m, "Plant", 1, "Response", 2);
  m = peico_model_connect (m, "Plant", 1, "SaveY", 1);
  m = peico_model_connect (m, "PID", 1, "SaveU", 1);

endfunction

function m = example_observer ()

  m = peico_model_new ("example_observer");
  m.settings.init = strjoin ({ ...
    "% Mass-spring-damper: x = [position; velocity]", ...
    "A = [0 1; -2 -0.5];  B = [0; 1];  C = [1 0];", ...
    "x0 = [1; 0];                                  % true initial state", ...
    "K = peico_acker (A, B, [-2 -3]);              % controller poles", ...
    "L = transpose (peico_acker (transpose (A), transpose (C), [-8 -9]));  % observer poles", ...
    "Nbar = -1 / (C * ((A - B*K) \\ B));            % unit DC gain", ...
    "noise_std = 0.01;"}, "\n");
  m.settings.tstop = 10;
  m.settings.solver = "rk45";

  m = peico_model_add (m, "Step", [30 60], "name", "Reference",
                       "time", "2", "final", "1");
  m = peico_model_add (m, "Gain", [130 58], "name", "Nbar", "K", "Nbar");
  m = peico_model_add (m, "Sum", [240 60], "name", "U", "signs", "++");
  m = peico_model_add (m, "StateSpace", [330 55], "name", "Plant",
                       "A", "A", "B", "B", "C", "eye(2)", "D", "0", "x0", "x0");
  m = peico_model_add (m, "Gain", [480 58], "name", "Measure", "K", "C");
  m = peico_model_add (m, "Noise", [480 150], "name", "Noise",
                       "std", "noise_std", "Ts", "0.01");
  m = peico_model_add (m, "Sum", [590 60], "name", "Ymeas", "signs", "++");
  m = peico_model_add (m, "Observer", [330 230], "name", "Observer",
                       "A", "A", "B", "B", "C", "C", "D", "0", "L", "L",
                       "x0", "[0; 0]");
  m = peico_model_add (m, "StateFeedback", [180 240], "name", "Feedback",
                       "K", "K");
  m = peico_model_add (m, "Mux", [600 200], "name", "Mux", "inputs", "2");
  m = peico_model_add (m, "ToPlot", [690 190], "name", "States",
                       "title", "True and estimated states", "inputs", "2",
                       "labels", "x1, x2, x1 estimated, x2 estimated");
  m = peico_model_add (m, "ToWorkspace", [690 300], "name", "SaveStates",
                       "variable", "x_obs");

  m = peico_model_connect (m, "Reference", 1, "Nbar", 1);
  m = peico_model_connect (m, "Nbar", 1, "U", 1);
  m = peico_model_connect (m, "Feedback", 1, "U", 2);
  m = peico_model_connect (m, "U", 1, "Plant", 1);
  m = peico_model_connect (m, "Plant", 1, "Measure", 1);
  m = peico_model_connect (m, "Measure", 1, "Ymeas", 1);
  m = peico_model_connect (m, "Noise", 1, "Ymeas", 2);
  m = peico_model_connect (m, "U", 1, "Observer", 1);
  m = peico_model_connect (m, "Ymeas", 1, "Observer", 2);
  m = peico_model_connect (m, "Observer", 1, "Feedback", 1);
  m = peico_model_connect (m, "Plant", 1, "Mux", 1);
  m = peico_model_connect (m, "Observer", 1, "Mux", 2);
  m = peico_model_connect (m, "Plant", 1, "States", 1);
  m = peico_model_connect (m, "Observer", 1, "States", 2);
  m = peico_model_connect (m, "Mux", 1, "SaveStates", 1);

endfunction

function m = example_discrete ()

  m = peico_model_new ("example_discrete");
  m.settings.init = strjoin ({ ...
    "% Digital PID control of 1/(s+1)^2 (edit and run again)", ...
    "Ts = 0.2;                     % sample time [s]", ...
    "Kp = 2; Ki = 1; Kd = 1; N = 5;  % N*Ts must be < 2", ...
    "umax = 3;                     % actuator limit", ...
    "% plant discretized with a zero-order hold (exact for 1/(s+1)^2)", ...
    "a = exp (-Ts);", ...
    "plant_num = [1-a-Ts*a, a^2-a+Ts*a];", ...
    "plant_den = [1, -2*a, a^2];"}, "\n");
  m.settings.tstop = 30;
  m.settings.solver = "discrete";

  m = peico_model_add (m, "Step", [30 95], "name", "Reference",
                       "time", "1", "final", "1");
  m = peico_model_add (m, "Sum", [150 95], "name", "Error", "signs", "+-");
  m = peico_model_add (m, "DiscretePID", [240 95], "name", "PID",
                       "Kp", "Kp", "Ki", "Ki", "Kd", "Kd", "N", "N",
                       "umin", "-umax", "umax", "umax", "Kb", "1", "Ts", "Ts");
  m = peico_model_add (m, "Sum", [370 95], "name", "PlantInput", "signs", "++");
  m = peico_model_add (m, "Step", [250 200], "name", "Disturbance",
                       "time", "15", "final", "-0.5");
  m = peico_model_add (m, "DiscreteTF", [470 92], "name", "Plant",
                       "num", "plant_num", "den", "plant_den", "Ts", "Ts");
  m = peico_model_add (m, "ToPlot", [640 60], "name", "Response",
                       "title", "Reference and output (discrete)", "inputs", "2",
                       "labels", "reference, output", "ylabel", "y");
  m = peico_model_add (m, "ToPlot", [500 290], "name", "Control",
                       "title", "Control signal", "ylabel", "u");
  m = peico_model_add (m, "ToWorkspace", [640 200], "name", "SaveY",
                       "variable", "y_dig");
  m = peico_model_add (m, "ToWorkspace", [370 290], "name", "SaveU",
                       "variable", "u_dig");

  m = peico_model_connect (m, "Reference", 1, "Error", 1);
  m = peico_model_connect (m, "Error", 1, "PID", 1);
  m = peico_model_connect (m, "PID", 1, "PlantInput", 1);
  m = peico_model_connect (m, "Disturbance", 1, "PlantInput", 2);
  m = peico_model_connect (m, "PlantInput", 1, "Plant", 1);
  m = peico_model_connect (m, "Plant", 1, "Error", 2);
  m = peico_model_connect (m, "Reference", 1, "Response", 1);
  m = peico_model_connect (m, "Plant", 1, "Response", 2);
  m = peico_model_connect (m, "PID", 1, "Control", 1);
  m = peico_model_connect (m, "Plant", 1, "SaveY", 1);
  m = peico_model_connect (m, "PID", 1, "SaveU", 1);

endfunction
