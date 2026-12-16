<p align="center"><img src="doc/logo.png" width="160" alt="Peico logo: a turtle whose shell is a block diagram"></p>

# Peico – Dynamic Systems Simulator

**Block diagram simulation of dynamic systems for GNU Octave.**

Peico is an Octave package with a graphical block diagram editor and a fast
C++ engine that simulates continuous, discrete and hybrid systems in the
time domain.

* Drag and drop editor built with Octave's own graphics (Qt), nothing else
  to install.
* C++ engine with no external libraries (only the C standard library).
* Continuous, discrete and multi-rate hybrid systems.
* Vector signals with automatic width inference and dimension checks.
* Algebraic loop detection that names the blocks of the loop.
* Solvers: `rk45` (Dormand-Prince) and `rk23` (Bogacki-Shampine) with
  variable step, `rk4`, `heun` and `euler` with fixed step.
* Block libraries: sources, math and routing, continuous, discrete, sinks
  (*To Workspace*, *To Plot*), control (PID, discrete PID, Luenberger
  observer, state feedback, lead-lag), electronics (RC, RLC, DC motor,
  inverting amplifier) and Octave functions.
* New libraries are discovered automatically: write one `.m` file
  ([how](doc/ADDING_BLOCKS.md)).
* Interface in English, Spanish and Italian.

## Install

Peico is in the [GNU Octave package index](https://gnu-octave.github.io/packages/peico/).
It needs Octave 7.1 or later and a C++ compiler (the Windows installer of
Octave already includes one):

```octave
pkg install -forge peico
pkg load peico
```

Or from the address of a release:

```octave
pkg install "https://github.com/carlosperezco/peico/archive/refs/tags/0.1.1.tar.gz"
```

From a local copy of this repository, build the archive and install it:

```octave
run ("/path/to/peico/tools/peico_make_release.m")   % creates ../peico-0.1.1.tar.gz
pkg install /path/to/peico-0.1.1.tar.gz
pkg load peico
```

To work on the code without installing, run `tools/peico_dev_setup.m`
(compiles the engine when needed and adds the folders to the path).

## Screenshots

PID control example (`peico_example ("pid")`), with the plot of the
reference and the output:

![PID example](Screenshots/PID.png)

Digital control with the discrete solver (`peico_example ("discrete")`);
discrete signals are drawn as stairs:

![Discrete example](Screenshots/Discrete.png)

State observer and controller (`peico_example ("observer")`):

![Observer example](Screenshots/Observer.png)

## Quick start

```octave
peico                       % open the editor
peico_example ("pid")       % PID control example
peico_example ("observer")  % state feedback with a Luenberger observer
peico_example ("discrete")  % digital PID control (discrete solver)
```

In the editor: double click a block in the library list to add it, drag from
an output port (right side) to an input port (left side) to connect,
double click a block to edit its parameters, press **F5** to run and **F6**
to check dimensions and algebraic loops.

Without the editor:

```octave
m = peico_model_new ("demo");
m = peico_model_add (m, "Sine",        [ 20 20], "name", "u", "frequency", "2*pi");
m = peico_model_add (m, "TransferFcn", [140 20], "name", "G", "den", "[0.1 1]");
m = peico_model_add (m, "ToWorkspace", [280 20], "name", "y", "variable", "y");
m = peico_model_connect (m, "u", 1, "G", 1);
m = peico_model_connect (m, "G", 1, "y", 1);
out = peico_sim (m, "tstop", 5);
plot (y.time, y.data)
```

## Tests

```octave
run ("tools/peico_run_tests.m")   % all built-in tests (package loaded)
```

`make -C src test-engine` runs the standalone C++ engine tests. Both run
automatically on GitHub Actions for Octave 7, 8 and 9.

## Documentation

* `help peico`, `help peico_sim`, `help peico_model_new`, ...
* [Architecture and numerical methods](doc/ARCHITECTURE.md)
* [Adding blocks and libraries](doc/ADDING_BLOCKS.md)
* [Guía paso a paso (español): compilar, instalar, probar y publicar](doc/GUIA_PASO_A_PASO.md)
* [Plan de pruebas (español)](doc/TEST_PLAN.md) and numerical validation: `tools/peico_validate.m`

## About

The logo (a turtle whose shell is a block diagram) is original artwork of
the project, released under the same MIT license.

Peico is a project of [DonatellaTech](https://donatellatech.com), a research
and development group that builds open source software. It is released
under the [MIT license](COPYING).

**About the name.** In Tairona tradition, Peico is the civilizing hero who
came from the sea and taught the people of Santa Marta, Colombia, to work
gold, carve stone, farm the land and weave their clothes. The name is used
as a respectful tribute to the Tairona culture and to its heirs, the Kogui,
Arhuaco, Wiwa and Kankuamo peoples of the Sierra Nevada de Santa Marta. It
does not claim ownership of their heritage or speak on their behalf, and
the project is not affiliated with or endorsed by them.

Voluntary donations: <https://buymeacoffee.com/carlosnperezm>. A donation is
not a payment for services: it gives no right to support, priority or any
kind of affiliation.
