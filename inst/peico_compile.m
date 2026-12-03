## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{C} =} peico_compile (@var{model})
## Translate a model into the flat numeric description used by the C++
## engine.  This is the bridge between the model (texts written by the
## user) and the engine (numbers):
##
## @enumerate
## @item run the model initialization code in the base workspace;
## @item evaluate every block parameter;
## @item call the @code{compile} function of each block definition, which
## chooses a C++ kernel and packs its parameters;
## @item translate links from block ids to indices.
## @end enumerate
##
## Errors name the block and parameter that caused them.  The result is
## normally passed to the engine by @code{peico_sim}; it is documented in
## @file{doc/ARCHITECTURE.md}.
## @seealso{peico_sim, peico_check}
## @end deftypefn

function C = peico_compile (m)

  S = m.settings;
  if (isfield (S, "init") && ! isempty (strtrim (S.init)))
    try
      evalin ("base", S.init);
    catch err
      error ("peico:init", "Peico: error in the model variables (init code): %s",
             err.message);
    end_try_catch
  endif

  nb = numel (m.blocks);
  C.kernel = cell (nb, 1);
  C.name   = cell (nb, 1);
  C.rp     = cell (nb, 1);
  C.ip     = cell (nb, 1);
  C.fcn    = cell (nb, 1);
  C.post   = cell (nb, 1);
  C.nin    = zeros (nb, 1);
  C.nout   = zeros (nb, 1);
  C.Ts     = zeros (nb, 1);
  C.ids    = zeros (nb, 1);
  has_fcn  = false;

  for i = 1:nb
    blk = m.blocks(i);
    def = peico_libraries ("find", blk.type);
    P = peico_model_params (def, blk.params);

    V = struct ();
    for k = 1:numel (def.params)
      p = def.params(k);
      if (strcmp (p.kind, "str"))
        V.(p.name) = P.(p.name);
      else
        try
          V.(p.name) = peico_eval (P.(p.name));
        catch err
          error ("peico:param", "%s",
                 peico_tr ("err_param", blk.name, p.name, err.message));
        end_try_catch
      endif
    endfor

    try
      s = def.compile (V, P);
    catch err
      error ("peico:param", "Block '%s': %s", blk.name, err.message);
    end_try_catch

    [nin, nout] = peico_model_ports (m, i);
    C.kernel{i} = s.kernel;
    C.name{i}   = blk.name;
    C.rp{i}     = get_or (s, "rp", []);
    C.ip{i}     = get_or (s, "ip", []);
    C.Ts(i)     = get_or (s, "Ts", 0);
    C.post{i}   = get_or (s, "post", []);
    C.nin(i)    = nin;
    C.nout(i)   = nout;
    C.ids(i)    = blk.id;
    if (isfield (s, "fcn") && ! isempty (s.fcn))
      C.fcn{i} = s.fcn;
      has_fcn = true;
    endif
  endfor
  if (! has_fcn)
    C = rmfield (C, "fcn");
  endif

  ## links: ids -> indices
  L = m.links;
  C.links = zeros (rows (L), 4);
  for r = 1:rows (L)
    a = find (C.ids == L(r,1), 1);
    b = find (C.ids == L(r,3), 1);
    if (isempty (a) || isempty (b))
      error ("peico:link", "Peico: a link refers to a block that does not exist");
    endif
    C.links(r,:) = [a L(r,2) b L(r,4)];
  endfor

  C.solver   = S.solver;
  C.t0       = 0;
  C.tstop    = S.tstop;
  C.h        = S.h;
  C.rtol     = S.rtol;
  C.atol     = S.atol;
  C.hmax     = S.hmax;
  C.mode     = "sim";

endfunction

function v = get_or (s, f, d)
  if (isfield (s, f))
    v = s.(f);
  else
    v = d;
  endif
endfunction
