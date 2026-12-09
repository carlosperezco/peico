# Peico – Dynamic Systems Simulator: adding blocks and libraries

Peico is built so that anyone can add blocks without touching the editor or
the engine core. There are two levels:

| Level | You write | Recompile? | Speed |
|-------|-----------|-----------|-------|
| 1. Octave library | one `.m` file | no | native (reuses an existing C++ kernel) |
| 2. C++ kernel | one `.cc` file + one line in the registry | yes (`pkg install` again) | native |

A third, quick option for prototypes is the **Octave function** block
(library *User defined*): `y = f(t, u)` with any Octave function. It is
convenient but slower, because Octave is called at every step.

---

## Level 1: a library in pure Octave

A library is **any function named `peico_lib_<something>`** on the Octave
load path. Peico finds it automatically (menu *View > Reload libraries*, or
`peico_libraries ("refresh")`, if Octave was already running).

Minimal example, file `peico_lib_mechanics.m`:

```octave
function lib = peico_lib_mechanics ()
  lib.id    = "mechanics";                     % unique id
  lib.label = {"Mechanics", "Mecánica", "Meccanica"};  % en, es, it
  lib.order = 75;                              % position in the list
  lib.color = [0.95 0.95 1.00];                % block colour

  b = {};
  b{end+1} = peico_block_def ("mech_MassSpring",
    "label",  {"Mass-spring-damper", "Masa-resorte-amortiguador", "Massa-molla-smorzatore"},
    "icon",   {"m x'' + c x' + k x", "= F"},
    "nin", 1, "nout", 1,
    "params", {"m", "1",   {"Mass [kg]", "Masa [kg]", "Massa [kg]"};
               "c", "0.5", {"Damping [N s/m]", "Amortiguamiento [N s/m]", "Smorzamento [N s/m]"};
               "k", "2",   {"Stiffness [N/m]", "Rigidez [N/m]", "Rigidezza [N/m]"}},
    "compile", @mass_compile);

  lib.blocks = [b{:}];
endfunction

function s = mass_compile (V, P)
  % V: evaluated parameters (numbers), P: their texts
  A = [0 1; -V.k/V.m, -V.c/V.m];
  B = [0; 1/V.m];
  C = [1 0];                     % output: position
  s = struct ("kernel", "ss", "rp", peico_pack_ss (A, B, C, 0, [0; 0]));
endfunction
```

Put the file in any folder, `addpath` that folder and the block appears in
the editor. You can distribute it as your own Octave package that depends on
`peico`.

### Rules

* **Type names** must be valid Octave identifiers and unique across all
  libraries. Use a prefix (`mech_`, `bio_`, ...) for third party libraries.
* **Parameters** are texts (Octave expressions) evaluated in the base
  workspace when the model is compiled, so users can write variable names
  (`Kp`, `A`, ...) defined in the model variables. Add a 4th column `"str"`
  to keep a parameter as text (for names, signs, options).
* **Port counts** can depend on the parameters: give a function handle,
  for example `"nin", @(P) numel (P.signs)` (it receives the texts; use
  `peico_eval (P.n, default)` to evaluate a number tolerantly).
* **`compile`** receives `V` (evaluated) and `P` (texts), validates them
  (throw `error (...)` with a clear message: Peico adds the block name) and
  returns a struct:

| field | meaning |
|-------|---------|
| `kernel` | name of the C++ kernel (table below) |
| `rp` | real parameters (row vector) |
| `ip` | integer parameters (row vector, optional) |
| `Ts` | sample time; > 0 makes the block discrete (optional) |
| `fcn` | function handle, only for the `octfcn` kernel |
| `post` | `struct ("kind", "workspace"/"plot", "name", ...)` for sinks |

### Available kernels and their parameters

| kernel | rp | ip | notes |
|--------|----|----|-------|
| `const` | values | | |
| `step` | `[t, before, after]` | | |
| `ramp` | `[slope, tstart, y0]` | | |
| `sine` | `[A, w, phase, bias]` | | |
| `pulse` | `[A, period, duty%, delay]` | | |
| `clock` | | | `y = t` |
| `noise` | `[mean, std, seed]` | | needs `Ts` |
| `fromws` | `[n, w, t(1..n), data row-major]` | | linear interpolation |
| `gain` | `[m, n, K row-major]` | | 1x1: element-wise |
| `sum` | | signs (+1/-1) | one per input |
| `product` | | ops (+1 multiply, -1 divide) | |
| `mathfcn` | | `[code]` | see `peico_lib_math.m` |
| `saturation`, `deadzone` | `[lo, hi]` | | |
| `mux` | | | concatenates inputs |
| `demux` | | widths (0 = equal split) | one per output |
| `selector` | | indices (1-based) | |
| `switch` | `[threshold]` | | 3 inputs |
| `relational` | | `[op]` 0 ==, 1 ~=, 2 <, 3 <=, 4 >, 5 >= | |
| `minmax` | | `[0 min / 1 max]` | |
| `integrator` | `[lo, hi, x0...]` | | |
| `derivative` | `[tau]` | | `s/(tau s + 1)` |
| `tf` | `peico_pack_tf (num, den)` | | per element of the input |
| `ss` | `peico_pack_ss (A, B, C, D, x0)` | | inputs are concatenated |
| `pid` | `[Kp Ki Kd N umin umax Kb xi0]` | | |
| `unitdelay` | `x0` | | needs `Ts` |
| `zoh` | | | needs `Ts` |
| `dtf`, `dss`, `dpid` | as `tf`, `ss`, `pid` | | need `Ts` |
| `dintegrator` | `[K, x0]` | | needs `Ts` |
| `toworkspace`, `toplot` | | `[decimation]` | record their input (`toplot`: several inputs, side by side) |
| `terminator` | | | |
| `octfcn` | `[out width, feedthrough]` | | with `fcn` |

Use `inf` limits as `±1e300` (the helpers in the built-in libraries do it).

---

## Level 2: a new C++ kernel

When no existing kernel fits, write one. The engine is plain C++ (only the C
standard library) and knows nothing about Octave.

1. Create `src/engine/blocks_<yourlib>.cc` (copy a kernel from
   `blocks_math.cc` or `blocks_continuous.cc` as template).
2. Declare and register it in `src/engine/peico_registry.cc`
   (`extern const Kernel K_name;` and `&K_name` in the table).
3. Reinstall the package (`pkg install` compiles every file of `src/engine`).
4. Use the kernel name in the `compile` function of a library block.

A kernel is a table of functions:

```cpp
#include "blocks_common.h"
namespace peico
{
  /* y = a * u^2 element-wise, rp = [a] */
  static int sq_setup (Block *b)
  {
    b->out_w[0] = b->in_w[0];      // output width (inputs are known here)
    b->feedthrough = 1;            // y depends directly on u
    return 0;                      // or: return blk_fail (b, "message");
  }
  static void sq_out (Block *b, double t)
  {
    for (int j = 0; j < b->out_w[0]; j++)
      b->y[0][j] = b->rp[0] * b->u[0][j] * b->u[0][j];
  }
  extern const Kernel K_square =
  //  name     prew setup     init output  deriv update break flags
    { "square", 0,  sq_setup, 0,   sq_out, 0,    0,     0,    KF_NONE };
}
```

| function | when | must |
|----------|------|------|
| `prew` | before input widths are known | set `out_w[k]` if it follows from the parameters (sources, vector initial conditions) |
| `setup` | once input widths are known | set `out_w`, `nx` (continuous states), `nd` (discrete states), `nw` (work memory), `feedthrough`; validate |
| `init` | before t0 | initial values of `x`, `xd`, `w` |
| `output` | every evaluation (discrete: only on sample hits) | write `y[k][j]`; a block with a jump in time must give the value before the jump when `b->sim->major` is 0 and `t` is exactly the jump (see `step_out`) |
| `deriv` | continuous blocks | write `dx[j]` from `x`, `u` |
| `update` | discrete blocks, on hits after all outputs | update `xd` |
| `nextbreak` | optional | next time with a discontinuity (the variable step solver stops there) |

Important for correctness and speed:

* `feedthrough = 1` only if `output` reads `u`. This is what the algebraic
  loop detection and the execution order rely on.
* Never allocate memory in `output`/`deriv`/`update`; ask for `nw` doubles of
  work memory in `setup`.
* Inputs and outputs are pointers into one shared buffer: no copies are made.
* Flags: `KF_DEFAULT_W1` (the width may default to 1 inside a feedback loop),
  `KF_RECORD` (sink), `KF_EXTERNAL` (calls Octave).

Run the standalone engine tests with `make test-engine` in `src/` and add a
test for your kernel in `src/test/test_engine.cc`.

## Translations

Every visible text accepts `{english, spanish, italian}`. Missing languages
fall back to English. Texts of the editor itself are in `inst/peico_tr.m`;
to add a language, add a column there and the code to `peico_lang.m`.

## Contributing

Contributions are welcome through pull requests at
<https://github.com/carlosperezco/peico>. Please keep the style of the
existing code (GNU Octave coding style), add tests, and release your code
under the MIT license.
