## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{model} =} peico_model_new ()
## @deftypefnx {} {@var{model} =} peico_model_new (@var{name})
## Create an empty Peico model.
##
## A model is a plain struct (no graphics) with the fields:
## @table @code
## @item blocks
## struct array: @code{id}, @code{type}, @code{name}, @code{pos}
## (@code{[x y width height]}, y grows downwards) and @code{params}
## (struct of parameter texts).
## @item links
## matrix with one row @code{[src_id src_port dst_id dst_port]} per
## connection.
## @item settings
## @code{solver}, @code{tstop}, @code{h}, @code{rtol}, @code{atol},
## @code{hmax} and @code{init} (Octave code evaluated in the base
## workspace before simulating, to define variables used by the blocks).
## @end table
##
## Example:
## @example
## m = peico_model_new ("demo");
## [m, s] = peico_model_add (m, "Sine", [50 50]);
## [m, p] = peico_model_add (m, "ToPlot", [200 50]);
## m = peico_model_connect (m, s, 1, p, 1);
## peico_sim (m);
## @end example
## @seealso{peico_model_add, peico_model_connect, peico_sim, peico}
## @end deftypefn

function m = peico_model_new (name)

  if (nargin < 1)
    name = "model";
  endif
  m.format   = "peico-1";
  m.name     = name;
  m.blocks   = struct ("id", {}, "type", {}, "name", {}, "pos", {},
                       "params", {});
  m.links    = zeros (0, 4);
  m.settings = peico_model_new_settings ();
  m.nextid   = 1;

endfunction

function s = peico_model_new_settings ()
  s.solver = "rk45";
  s.tstop  = 10;
  s.h      = 0;
  s.rtol   = 1e-4;
  s.atol   = 1e-6;
  s.hmax   = 0;
  s.init   = "";
endfunction
