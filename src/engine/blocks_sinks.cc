/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * blocks_sinks.cc : sinks and user (Octave) function block.
 */
#include "blocks_common.h"

namespace peico
{
  /* ---- To Workspace / To Plot: ip = [decimation] -------------------- */
  /* The engine records the inputs at every major step (see Sim::record);
     the host decides what to do with the data (variable or figure).
     To Plot may have several inputs: they are recorded side by side.  */
  static int rec_setup (Block *b)
  {
    if (b->nin != 1)
      return blk_fail (b, "needs exactly one input");
    return 0;
  }
  static int plot_setup (Block *b)
  {
    if (b->nin < 1)
      return blk_fail (b, "needs at least one input");
    return 0;
  }
  extern const Kernel K_toworkspace =
    { "toworkspace", 0, rec_setup, 0, 0, 0, 0, 0, KF_RECORD };
  extern const Kernel K_toplot =
    { "toplot", 0, plot_setup, 0, 0, 0, 0, 0, KF_RECORD };

  /* ---- Terminator: accepts a signal and does nothing ---------------- */
  extern const Kernel K_terminator =
    { "terminator", 0, 0, 0, 0, 0, 0, 0, KF_NONE };

  /* ---- Octave function: rp = [output width, direct feedthrough] -----
     y = f(t, u) evaluated by the host through Sim::ext.               */
  static void octfcn_prew (Block *b)
  {
    if (b->nrp >= 1 && b->rp[0] >= 1)
      b->out_w[0] = (int) b->rp[0];
  }
  static int octfcn_setup (Block *b)
  {
    if (b->nrp < 2 || b->rp[0] < 1)
      return blk_fail (b, "the output width must be at least 1");
    if (! b->sim->ext)
      return blk_fail (b, "no host available to evaluate the function");
    b->out_w[0] = (int) b->rp[0];
    b->feedthrough = b->nin > 0 && b->rp[1] != 0;
    return 0;
  }
  static void octfcn_out (Block *b, double t)
  {
    Sim *s = b->sim;
    const double *u = b->nin > 0 ? b->u[0] : 0;
    int nu = b->nin > 0 ? b->in_w[0] : 0;
    if (s->ext (s->extctx, b->index, t, u, nu, b->y[0], b->out_w[0]) != 0)
      blk_fail (b, "%s", s->err[0] ? s->err : "function evaluation failed");
  }
  extern const Kernel K_octfcn =
    { "octfcn", octfcn_prew, octfcn_setup, 0, octfcn_out, 0, 0, 0,
      KF_EXTERNAL };
}
