/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * blocks_math.cc : math operators and signal routing.
 */
#include "blocks_common.h"

namespace peico
{
  /* ---- Gain: rp = [m, n, K (m x n, row major)] ---------------------- */
  /* 1x1 K multiplies element-wise; otherwise y = K*u (u has n rows).  */
  static int gain_setup (Block *b)
  {
    int m = (int) b->rp[0], n = (int) b->rp[1];
    if (m < 1 || n < 1 || b->nrp != 2 + m * n)
      return blk_fail (b, "invalid gain");
    if (m == 1 && n == 1)
      b->out_w[0] = b->in_w[0];
    else
      {
        if (b->in_w[0] != n)
          return blk_fail (b, "gain is %dx%d but the input has width %d",
                           m, n, b->in_w[0]);
        b->out_w[0] = m;
      }
    b->feedthrough = 1;
    return 0;
  }
  static void gain_out (Block *b, double)
  {
    int m = (int) b->rp[0], n = (int) b->rp[1];
    const double *K = b->rp + 2, *u = b->u[0];
    double *y = b->y[0];
    if (m == 1 && n == 1)
      {
        double k = K[0];
        for (int j = 0; j < b->out_w[0]; j++)
          y[j] = k * u[j];
        return;
      }
    for (int i = 0; i < m; i++)
      {
        double acc = 0;
        const double *Ki = K + i * n;
        for (int j = 0; j < n; j++)
          acc += Ki[j] * u[j];
        y[i] = acc;
      }
  }
  extern const Kernel K_gain =
    { "gain", 0, gain_setup, 0, gain_out, 0, 0, 0, KF_NONE };

  /* ---- Sum: ip = signs (+1 / -1), one per input --------------------- */
  static int sum_setup (Block *b)
  {
    if (b->nip != b->nin || b->nin < 1)
      return blk_fail (b, "the signs do not match the number of inputs");
    b->feedthrough = 1;
    if (b->nin == 1)
      {
        b->out_w[0] = 1;          /* sum of the elements */
        return 0;
      }
    int w = ew_width (b);
    if (w < 0) return -1;
    b->out_w[0] = w;
    return 0;
  }
  static void sum_out (Block *b, double)
  {
    double *y = b->y[0];
    if (b->nin == 1)
      {
        double acc = 0;
        for (int j = 0; j < b->in_w[0]; j++)
          acc += b->u[0][j];
        y[0] = b->ip[0] * acc;
        return;
      }
    int w = b->out_w[0];
    for (int j = 0; j < w; j++)
      {
        double acc = 0;
        for (int k = 0; k < b->nin; k++)
          acc += b->ip[k] * in_at (b, k, j);
        y[j] = acc;
      }
  }
  extern const Kernel K_sum =
    { "sum", 0, sum_setup, 0, sum_out, 0, 0, 0, KF_NONE };

  /* ---- Product: ip = ops (+1 multiply, -1 divide) ------------------ */
  static void prod_out (Block *b, double)
  {
    double *y = b->y[0];
    if (b->nin == 1)
      {
        double acc = 1;
        for (int j = 0; j < b->in_w[0]; j++)
          acc *= b->u[0][j];
        y[0] = b->ip[0] > 0 ? acc : 1.0 / acc;
        return;
      }
    int w = b->out_w[0];
    for (int j = 0; j < w; j++)
      {
        double acc = 1;
        for (int k = 0; k < b->nin; k++)
          {
            double v = in_at (b, k, j);
            if (b->ip[k] > 0) acc *= v; else acc /= v;
          }
        y[j] = acc;
      }
  }
  extern const Kernel K_product =
    { "product", 0, sum_setup, 0, prod_out, 0, 0, 0, KF_NONE };

  /* ---- Math function: ip[0] = code ---------------------------------- */
  enum
  {
    MF_ABS, MF_SIN, MF_COS, MF_TAN, MF_EXP, MF_LOG, MF_SQRT, MF_SQUARE,
    MF_RECIP, MF_TANH, MF_ATAN, MF_SIGN, MF_NEG, MF_LOG10, MF_ASIN,
    MF_ACOS, MF_FLOOR, MF_CEIL, MF_ROUND, MF_COUNT
  };
  static int same_setup (Block *b)
  {
    b->out_w[0] = b->in_w[0];
    b->feedthrough = 1;
    return 0;
  }
  static int mathfcn_setup (Block *b)
  {
    if (b->nip < 1 || b->ip[0] < 0 || b->ip[0] >= MF_COUNT)
      return blk_fail (b, "unknown function");
    return same_setup (b);
  }
  static void mathfcn_out (Block *b, double)
  {
    const double *u = b->u[0];
    double *y = b->y[0];
    int w = b->out_w[0];
    switch (b->ip[0])
      {
      case MF_ABS:    for (int j = 0; j < w; j++) y[j] = fabs (u[j]); break;
      case MF_SIN:    for (int j = 0; j < w; j++) y[j] = sin (u[j]); break;
      case MF_COS:    for (int j = 0; j < w; j++) y[j] = cos (u[j]); break;
      case MF_TAN:    for (int j = 0; j < w; j++) y[j] = tan (u[j]); break;
      case MF_EXP:    for (int j = 0; j < w; j++) y[j] = exp (u[j]); break;
      case MF_LOG:    for (int j = 0; j < w; j++) y[j] = log (u[j]); break;
      case MF_SQRT:   for (int j = 0; j < w; j++) y[j] = sqrt (u[j]); break;
      case MF_SQUARE: for (int j = 0; j < w; j++) y[j] = u[j] * u[j]; break;
      case MF_RECIP:  for (int j = 0; j < w; j++) y[j] = 1.0 / u[j]; break;
      case MF_TANH:   for (int j = 0; j < w; j++) y[j] = tanh (u[j]); break;
      case MF_ATAN:   for (int j = 0; j < w; j++) y[j] = atan (u[j]); break;
      case MF_SIGN:
        for (int j = 0; j < w; j++)
          y[j] = u[j] > 0 ? 1 : (u[j] < 0 ? -1 : 0);
        break;
      case MF_NEG:    for (int j = 0; j < w; j++) y[j] = -u[j]; break;
      case MF_LOG10:  for (int j = 0; j < w; j++) y[j] = log10 (u[j]); break;
      case MF_ASIN:   for (int j = 0; j < w; j++) y[j] = asin (u[j]); break;
      case MF_ACOS:   for (int j = 0; j < w; j++) y[j] = acos (u[j]); break;
      case MF_FLOOR:  for (int j = 0; j < w; j++) y[j] = floor (u[j]); break;
      case MF_CEIL:   for (int j = 0; j < w; j++) y[j] = ceil (u[j]); break;
      case MF_ROUND:  for (int j = 0; j < w; j++) y[j] = round (u[j]); break;
      }
  }
  extern const Kernel K_mathfcn =
    { "mathfcn", 0, mathfcn_setup, 0, mathfcn_out, 0, 0, 0, KF_NONE };

  /* ---- Saturation: rp = [lower, upper] ------------------------------ */
  static int lohi_setup (Block *b)
  {
    if (b->nrp < 2 || b->rp[0] > b->rp[1])
      return blk_fail (b, "the lower limit must not exceed the upper limit");
    return same_setup (b);
  }
  static void sat_out (Block *b, double)
  {
    double lo = b->rp[0], hi = b->rp[1];
    for (int j = 0; j < b->out_w[0]; j++)
      b->y[0][j] = clampd (b->u[0][j], lo, hi);
  }
  extern const Kernel K_sat =
    { "saturation", 0, lohi_setup, 0, sat_out, 0, 0, 0, KF_NONE };

  /* ---- Dead zone: rp = [start, end] -------------------------------- */
  static void dz_out (Block *b, double)
  {
    double lo = b->rp[0], hi = b->rp[1];
    for (int j = 0; j < b->out_w[0]; j++)
      {
        double v = b->u[0][j];
        b->y[0][j] = v > hi ? v - hi : (v < lo ? v - lo : 0);
      }
  }
  extern const Kernel K_deadzone =
    { "deadzone", 0, lohi_setup, 0, dz_out, 0, 0, 0, KF_NONE };

  /* ---- Mux: concatenates its inputs --------------------------------- */
  static int mux_setup (Block *b)
  {
    int w = 0;
    for (int k = 0; k < b->nin; k++)
      w += b->in_w[k];
    b->out_w[0] = w;
    b->feedthrough = 1;
    return 0;
  }
  static void mux_out (Block *b, double)
  {
    double *y = b->y[0];
    for (int k = 0; k < b->nin; k++)
      {
        memcpy (y, b->u[k], sizeof (double) * b->in_w[k]);
        y += b->in_w[k];
      }
  }
  extern const Kernel K_mux =
    { "mux", 0, mux_setup, 0, mux_out, 0, 0, 0, KF_NONE };

  /* ---- Demux: ip = widths of each output (0 = equal split) ---------- */
  static int demux_setup (Block *b)
  {
    int n = b->nout, total = 0, autos = 0;
    for (int k = 0; k < n; k++)
      {
        int wk = k < b->nip ? b->ip[k] : 0;
        if (wk < 0)
          return blk_fail (b, "negative output width");
        if (wk == 0) autos++; else total += wk;
      }
    int rest = b->in_w[0] - total;
    if (rest < 0 || (autos == 0 && rest != 0)
        || (autos > 0 && (rest % autos != 0 || rest == 0)))
      return blk_fail (b, "input width %d cannot be split into %d outputs "
                       "as requested", b->in_w[0], n);
    for (int k = 0; k < n; k++)
      {
        int wk = k < b->nip ? b->ip[k] : 0;
        b->out_w[k] = wk ? wk : rest / autos;
      }
    b->feedthrough = 1;
    return 0;
  }
  static void demux_out (Block *b, double)
  {
    const double *u = b->u[0];
    for (int k = 0; k < b->nout; k++)
      {
        memcpy (b->y[k], u, sizeof (double) * b->out_w[k]);
        u += b->out_w[k];
      }
  }
  extern const Kernel K_demux =
    { "demux", 0, demux_setup, 0, demux_out, 0, 0, 0, KF_NONE };

  /* ---- Selector: ip = indices (1-based) ----------------------------- */
  static int sel_setup (Block *b)
  {
    if (b->nip < 1)
      return blk_fail (b, "no indices");
    for (int j = 0; j < b->nip; j++)
      if (b->ip[j] < 1 || b->ip[j] > b->in_w[0])
        return blk_fail (b, "index %d is out of range 1..%d",
                         b->ip[j], b->in_w[0]);
    b->out_w[0] = b->nip;
    b->feedthrough = 1;
    return 0;
  }
  static void sel_out (Block *b, double)
  {
    for (int j = 0; j < b->nip; j++)
      b->y[0][j] = b->u[0][b->ip[j] - 1];
  }
  extern const Kernel K_selector =
    { "selector", 0, sel_setup, 0, sel_out, 0, 0, 0, KF_NONE };

  /* ---- Switch: inputs (u1, control, u3), rp = [threshold] ----------- */
  static int switch_setup (Block *b)
  {
    if (b->nin != 3)
      return blk_fail (b, "needs three inputs");
    int w = ew_width (b);
    if (w < 0) return -1;
    b->out_w[0] = w;
    b->feedthrough = 1;
    return 0;
  }
  static void switch_out (Block *b, double)
  {
    double thr = b->rp[0];
    for (int j = 0; j < b->out_w[0]; j++)
      b->y[0][j] = in_at (b, 1, j) >= thr ? in_at (b, 0, j) : in_at (b, 2, j);
  }
  extern const Kernel K_switch =
    { "switch", 0, switch_setup, 0, switch_out, 0, 0, 0, KF_NONE };

  /* ---- Relational: ip[0]: 0 ==, 1 ~=, 2 <, 3 <=, 4 >, 5 >= ---------- */
  static int rel_setup (Block *b)
  {
    if (b->nin != 2 || b->nip < 1 || b->ip[0] < 0 || b->ip[0] > 5)
      return blk_fail (b, "invalid operator");
    int w = ew_width (b);
    if (w < 0) return -1;
    b->out_w[0] = w;
    b->feedthrough = 1;
    return 0;
  }
  static void rel_out (Block *b, double)
  {
    int op = b->ip[0];
    for (int j = 0; j < b->out_w[0]; j++)
      {
        double a = in_at (b, 0, j), c = in_at (b, 1, j);
        int r = 0;
        switch (op)
          {
          case 0: r = a == c; break;
          case 1: r = a != c; break;
          case 2: r = a <  c; break;
          case 3: r = a <= c; break;
          case 4: r = a >  c; break;
          case 5: r = a >= c; break;
          }
        b->y[0][j] = r;
      }
  }
  extern const Kernel K_relational =
    { "relational", 0, rel_setup, 0, rel_out, 0, 0, 0, KF_NONE };

  /* ---- MinMax: ip[0]: 0 min, 1 max ---------------------------------- */
  static int minmax_setup (Block *b)
  {
    b->feedthrough = 1;
    if (b->nin == 1)
      {
        b->out_w[0] = 1;
        return 0;
      }
    int w = ew_width (b);
    if (w < 0) return -1;
    b->out_w[0] = w;
    return 0;
  }
  static void minmax_out (Block *b, double)
  {
    int mx = b->nip > 0 && b->ip[0] == 1;
    if (b->nin == 1)
      {
        double r = b->u[0][0];
        for (int j = 1; j < b->in_w[0]; j++)
          {
            double v = b->u[0][j];
            if (mx ? v > r : v < r) r = v;
          }
        b->y[0][0] = r;
        return;
      }
    for (int j = 0; j < b->out_w[0]; j++)
      {
        double r = in_at (b, 0, j);
        for (int k = 1; k < b->nin; k++)
          {
            double v = in_at (b, k, j);
            if (mx ? v > r : v < r) r = v;
          }
        b->y[0][j] = r;
      }
  }
  extern const Kernel K_minmax =
    { "minmax", 0, minmax_setup, 0, minmax_out, 0, 0, 0, KF_NONE };
}
