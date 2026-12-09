# Peico – Dynamic Systems Simulator: architecture

```
 ┌──────────────────────────────┐    ┌───────────────────────────────┐
 │ Editor (view + controller)   │    │ Scripts                       │
 │ peico.m, private/gui_*.m     │    │ peico_model_*, peico_sim      │
 └──────────────┬───────────────┘    └───────────────┬───────────────┘
                │ edits a plain struct (the model)    │
                ▼                                     ▼
 ┌────────────────────────────────────────────────────────────────────┐
 │ Model layer (no graphics): peico_model_new/add/connect/remove/set,  │
 │ peico_save/load. Block types come from the libraries peico_lib_*.m  │
 └──────────────────────────────┬─────────────────────────────────────┘
                                ▼
 ┌────────────────────────────────────────────────────────────────────┐
 │ Coordinator: peico_compile (texts -> numbers, kernels, links),      │
 │ peico_sim / peico_check (run engine, deliver results)               │
 └──────────────────────────────┬─────────────────────────────────────┘
                                ▼  __peico_sim__ (.oct gateway, the only
                                │   file that includes Octave headers)
 ┌────────────────────────────────────────────────────────────────────┐
 │ C++ engine (src/engine, C standard library only)                    │
 │ widths -> setup -> algebraic loops / order -> memory -> solver      │
 └────────────────────────────────────────────────────────────────────┘
```

Each layer only talks to the one below it. The editor never computes
anything numeric, and the engine never sees a string expression or a
graphics handle.

## The model

A model is a struct that can be saved as text (`.peico`):

* `blocks(i)`: `id` (stable integer), `type`, `name`, `pos = [x y w h]`,
  `params` (struct of texts).
* `links`: matrix, one row `[src_id src_port dst_id dst_port]` per link.
* `settings`: `solver`, `tstop`, `h`, `rtol`, `atol`, `hmax`, `init`.

## Compiled model (input of `__peico_sim__`)

`peico_compile` returns a struct with one entry per block: `kernel`, `name`,
`rp`, `ip`, `nin`, `nout`, `Ts`, optional `fcn`; `links` (indices, 1-based);
and the settings. With `mode = "check"` the engine stops after the analysis.

## Engine pipeline

1. **Connections.** Every input must have exactly one source; an output may
   feed any number of inputs.
2. **Signal widths.** Kernels with widths fixed by parameters set them first
   (`prew`). Then each block whose inputs are known is set up (`setup`),
   which fixes its outputs and validates its inputs; repeat until done.
   In a feedback loop with no fixed width, one block is assumed scalar and
   any inconsistency is reported.
3. **Execution order and algebraic loops.** A directed graph is built with
   an edge `src -> dst` only when `dst` has direct feedthrough (its output
   reads its input). A topological sort (Kahn) gives the evaluation order;
   if it fails, the remaining blocks contain a cycle of feedthrough blocks:
   an algebraic loop. The cycle is extracted and reported by block name.
4. **Memory.** All outputs live in one contiguous buffer; inputs are
   pointers into it (no copies during the simulation). Continuous states
   live in one vector `X`, so the solvers work on plain arrays.
5. **Simulation.** At each major time step: mark sample hits, compute all
   outputs in order, record sinks, update discrete states, integrate the
   continuous states up to the next step.

## Hybrid semantics

* Inside a solver step (Runge-Kutta stages, `Sim::major == 0`) a source
  with a jump in time returns the value before the jump when a stage falls
  exactly on it: that stage belongs to the interval that ends at the jump.
  The jump takes effect at the next major step.
* Discrete blocks (`Ts > 0`) compute their output only on sample hits and
  hold it until the next hit (zero-order hold). Their states are updated
  after all outputs of the hit.
* Variable step solvers never step over a sample hit or a known
  discontinuity (step, pulse, from-workspace breakpoints): the step is
  shortened to land exactly on it.
* Fixed step solvers require sample times that are integer multiples of the
  step (this is checked).

## Solvers (approximation of the continuous part)

| name | method | order | step |
|------|--------|-------|------|
| `rk45` | Dormand-Prince 5(4) | 5 | variable, error control |
| `rk23` | Bogacki-Shampine 3(2) | 3 | variable, error control |
| `rk4` | classic Runge-Kutta | 4 | fixed |
| `heun` | Heun (explicit trapezoidal) | 2 | fixed |
| `euler` | forward Euler | 1 | fixed |
| `discrete` | only discrete blocks | - | from hit to hit |

Variable step control: mixed error norm
`sqrt(mean((e_i / (atol + rtol * |x_i|))^2)) <= 1`, step factor
`0.9 * err^(-1/(q+1))` limited to [0.2, 5], starting step as in Hairer,
Nørsett and Wanner, *Solving ODE I*, section II.4. All methods are textbook
methods with public coefficients.

## Performance notes

* No allocation inside the time loop; no virtual calls (plain function
  pointers); no copies of signals.
* `make test-engine` in `src/` runs the standalone tests; one million RK4
  steps of a PID loop take about 0.2 s on a laptop.
* All solvers are explicit: on stiff systems (very different time
  constants) they need very small steps. An implicit solver (BDF or
  Rosenbrock) is a planned addition.
