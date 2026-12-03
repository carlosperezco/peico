/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * peico_registry.cc : the list of compiled block kernels.
 *
 * TO ADD A NEW KERNEL
 *   1. write it in a new file src/engine/blocks_<yourlib>.cc
 *      (copy any kernel from blocks_math.cc as a template);
 *   2. declare it below with  extern const Kernel K_yourname;
 *   3. add  &K_yourname  to the table.
 * The Makefile compiles every .cc file in src/engine automatically.
 * See doc/ADDING_BLOCKS.md for the full guide.
 */
#include <cstring>
#include "peico_engine.h"

namespace peico
{
  /* sources */
  extern const Kernel K_const, K_step, K_ramp, K_sine, K_pulse, K_clock,
    K_noise, K_fromws;
  /* math and routing */
  extern const Kernel K_gain, K_sum, K_product, K_mathfcn, K_sat,
    K_deadzone, K_mux, K_demux, K_selector, K_switch, K_relational,
    K_minmax;
  /* continuous */
  extern const Kernel K_integrator, K_derivative, K_tf, K_ss, K_pid;
  /* discrete */
  extern const Kernel K_unitdelay, K_zoh, K_dtf, K_dss, K_dpid,
    K_dintegrator;
  /* sinks and user */
  extern const Kernel K_toworkspace, K_toplot, K_terminator, K_octfcn;

  static const Kernel *const TABLE[] =
  {
    &K_const, &K_step, &K_ramp, &K_sine, &K_pulse, &K_clock, &K_noise,
    &K_fromws,
    &K_gain, &K_sum, &K_product, &K_mathfcn, &K_sat, &K_deadzone, &K_mux,
    &K_demux, &K_selector, &K_switch, &K_relational, &K_minmax,
    &K_integrator, &K_derivative, &K_tf, &K_ss, &K_pid,
    &K_unitdelay, &K_zoh, &K_dtf, &K_dss, &K_dpid, &K_dintegrator,
    &K_toworkspace, &K_toplot, &K_terminator, &K_octfcn
  };

  static const int NTABLE = (int) (sizeof (TABLE) / sizeof (TABLE[0]));

  const Kernel *find_kernel (const char *name)
  {
    for (int i = 0; i < NTABLE; i++)
      if (! strcmp (TABLE[i]->name, name))
        return TABLE[i];
    return 0;
  }

  int kernel_count () { return NTABLE; }
  const Kernel *kernel_at (int i)
  {
    return (i >= 0 && i < NTABLE) ? TABLE[i] : 0;
  }
}
