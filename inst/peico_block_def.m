## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT

## -*- texinfo -*-
## @deftypefn {} {@var{def} =} peico_block_def (@var{type}, @var{prop}, @var{value}, @dots{})
## Create the definition of a block type for a Peico library.
##
## This is the function used by every library file (@code{peico_lib_*.m})
## to describe its blocks.  @var{type} is a unique identifier (a valid
## Octave variable name; third party libraries should use a prefix such as
## @code{"mylib_Filter"}).  Properties:
##
## @table @code
## @item label
## Name shown in the library browser: a string or a cell
## @code{@{english, spanish, italian@}}.
## @item params
## Cell array with one row per parameter:
## @code{@{name, default, description@}} or
## @code{@{name, default, description, kind@}}.  @var{default} is the text
## shown to the user (an Octave expression), @var{description} a string or a
## cell @code{@{en, es, it@}}, and @var{kind} is @code{"num"} (evaluated in
## the base workspace, the default) or @code{"str"} (kept as text).
## @item nin, nout
## Number of input / output ports: a number or a function handle
## @code{@@(P) ...} receiving the parameter texts.
## @item compile
## Handle @code{@@(V, P) ...} that receives the evaluated parameters
## @var{V} and their texts @var{P} and returns a struct with the fields
## @code{kernel} (name of the C++ kernel), @code{rp} (real parameters),
## @code{ip} (integer parameters), and optionally @code{Ts} (sample
## time), @code{fcn} (function handle for user blocks) and @code{post}
## (what to do with recorded data).
## @item icon
## Text drawn inside the block, or a handle @code{@@(P) ...} returning it.
## @item size
## Default size @code{[width height]} in canvas units.
## @item help
## Short help text (string or @code{@{en, es, it@}}).
## @end table
##
## See @file{doc/ADDING_BLOCKS.md} in the package for a complete guide.
## @seealso{peico_libraries}
## @end deftypefn

function def = peico_block_def (type, varargin)

  if (! ischar (type) || ! isvarname (type))
    error ("peico_block_def: TYPE must be a valid identifier, got '%s'",
           num2str (type));
  endif
  if (mod (numel (varargin), 2))
    error ("peico_block_def: properties must come in name/value pairs");
  endif

  def.type    = type;
  def.label   = type;
  def.icon    = "";
  def.nin     = 1;
  def.nout    = 1;
  def.params  = struct ("name", {}, "default", {}, "desc", {}, "kind", {});
  def.compile = [];
  def.size    = [70 44];
  def.help    = "";
  def.library = "";

  for k = 1:2:numel (varargin)
    prop = lower (varargin{k});
    val  = varargin{k+1};
    switch (prop)
      case "params"
        def.params = parse_params (type, val);
      case {"label", "icon", "nin", "nout", "compile", "size", "help"}
        def.(prop) = val;
      otherwise
        error ("peico_block_def: unknown property '%s'", varargin{k});
    endswitch
  endfor

  if (! is_function_handle (def.compile))
    error ("peico_block_def: block '%s' needs a 'compile' function handle",
           type);
  endif

endfunction

function p = parse_params (type, c)
  p = struct ("name", {}, "default", {}, "desc", {}, "kind", {});
  if (isempty (c))
    return;
  endif
  if (! iscell (c) || ! any (columns (c) == [3 4]))
    error ("peico_block_def: params of '%s' must be a cell with 3 or 4 columns",
           type);
  endif
  for i = 1:rows (c)
    if (! isvarname (c{i,1}))
      error ("peico_block_def: invalid parameter name in '%s'", type);
    endif
    kind = "num";
    if (columns (c) == 4 && ! isempty (c{i,4}))
      kind = c{i,4};
    endif
    p(i).name    = c{i,1};
    p(i).default = c{i,2};
    p(i).desc    = c{i,3};
    p(i).kind    = kind;
  endfor
endfunction
