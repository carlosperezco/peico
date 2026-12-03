## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn  {} {@var{libs} =} peico_libraries ()
## @deftypefnx {} {@var{libs} =} peico_libraries ("refresh")
## @deftypefnx {} {@var{def} =} peico_libraries ("find", @var{type})
## List the block libraries available to Peico.
##
## A library is any function named @code{peico_lib_<something>} found on
## the Octave load path.  To add your own library just put such a file in
## a folder on the path (see @file{doc/ADDING_BLOCKS.md}); no registration
## is needed.  The list is cached; call @code{peico_libraries ("refresh")}
## after adding a library while Octave is running.
##
## With @code{"find"} the definition of one block type is returned (an
## error is thrown if it does not exist).
## @seealso{peico_block_def}
## @end deftypefn

function out = peico_libraries (cmd, type)

  persistent libs index;

  if (nargin < 1)
    cmd = "";
  endif

  if (isempty (libs) || strcmp (cmd, "refresh"))
    [libs, index] = scan ();
  endif

  if (strcmp (cmd, "find"))
    if (! isfield (index, type))
      error ("peico:unknownblock",
             "Peico: unknown block type '%s'. Is its library on the path?",
             type);
    endif
    ij = index.(type);
    out = libs(ij(1)).blocks(ij(2));
  else
    out = libs;
  endif

endfunction

function [libs, index] = scan ()

  names = {};
  dirs = strsplit (path (), pathsep ());
  for d = 1:numel (dirs)
    f = dir (fullfile (dirs{d}, "peico_lib_*.m"));
    for k = 1:numel (f)
      [~, nm] = fileparts (f(k).name);
      names{end+1} = nm;
    endfor
  endfor
  names = unique (names);

  libs = struct ("id", {}, "label", {}, "order", {}, "color", {},
                 "blocks", {});
  index = struct ();
  for i = 1:numel (names)
    try
      L = feval (names{i});
    catch err
      warning ("peico:library", "Peico: library %s could not be loaded: %s",
               names{i}, err.message);
      continue;
    end_try_catch
    if (! isfield (L, "order")) L.order = 100; endif
    if (! isfield (L, "color")) L.color = [0.96 0.96 0.96]; endif
    if (! isfield (L, "id"))    L.id = names{i}; endif
    if (! isfield (L, "label")) L.label = L.id; endif
    if (! isfield (L, "blocks"))
      continue;
    endif
    for b = 1:numel (L.blocks)
      L.blocks(b).library = L.id;
    endfor
    libs(end+1) = struct ("id", L.id, "label", {L.label}, "order", L.order,
                         "color", L.color, "blocks", L.blocks);
  endfor

  if (! isempty (libs))
    [~, p] = sort ([libs.order]);
    libs = libs(p);
  endif

  for i = 1:numel (libs)
    for b = 1:numel (libs(i).blocks)
      t = libs(i).blocks(b).type;
      if (isfield (index, t))
        warning ("peico:library",
                 "Peico: block type '%s' is defined twice; using the first",
                 t);
        continue;
      endif
      index.(t) = [i b];
    endfor
  endfor

endfunction

%!test
%! libs = peico_libraries ("refresh");
%! assert (numel (libs) >= 8);
%! types = arrayfun (@(L) {L.blocks.type}, libs, "uniformoutput", false);
%! types = [types{:}];
%! assert (numel (unique (types)), numel (types));

%!test
%! ## every block of every library compiles with its default parameters
%! ## and uses a kernel that exists in the C++ engine
%! evalin ("base", "A = [0 1; -2 -3]; B = [0; 1]; C = [1 0]; K = [1 1]; L = [5; 6];");
%! kernels = __peico_sim__ ("kernels");
%! libs = peico_libraries ();
%! for i = 1:numel (libs)
%!   for j = 1:numel (libs(i).blocks)
%!     def = libs(i).blocks(j);
%!     m = peico_model_add (peico_model_new (), def.type, [0 0]);
%!     [nin, nout] = peico_model_ports (m, 1);
%!     assert (nin >= 0 && nout >= 0);
%!     C = peico_compile (m);
%!     assert (any (strcmp (C.kernel{1}, kernels)),
%!             sprintf ("%s uses unknown kernel %s", def.type, C.kernel{1}));
%!   endfor
%! endfor
