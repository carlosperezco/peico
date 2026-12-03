/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * blocks_common.h : small helpers shared by the block kernels.
 */
#ifndef PEICO_BLOCKS_COMMON_H
#define PEICO_BLOCKS_COMMON_H

#include <cmath>
#include <cstring>
#include "peico_engine.h"

namespace peico
{
  /* Element-wise blocks: every input has the same width or width 1
     (a scalar is expanded).  Returns the resulting width or -1.       */
  static inline int ew_width (Block *b)
  {
    int w = 1;
    for (int k = 0; k < b->nin; k++)
      if (b->in_w[k] != 1)
        {
          if (w != 1 && b->in_w[k] != w)
            {
              blk_fail (b, "inputs have different widths (%d and %d); "
                        "use the same width or a scalar", w, b->in_w[k]);
              return -1;
            }
          w = b->in_w[k];
        }
    return w;
  }

  /* input k, element j, with scalar expansion */
  static inline double in_at (const Block *b, int k, int j)
  {
    return b->in_w[k] == 1 ? b->u[k][0] : b->u[k][j];
  }

  static inline double clampd (double v, double lo, double hi)
  {
    return v < lo ? lo : (v > hi ? hi : v);
  }

  /* Canonical (controller form) realization of a SISO transfer function
     num(s)/den(s), coefficients in descending powers.  Writes
       a[0..n-1] : den coefficients a1..an after normalization
       c[0..n-1] : output row
       *d        : direct feedthrough
     and returns the order n, or -1 if improper / invalid.             */
  static inline int tf_realize (const double *num, int nn,
                                const double *den, int nd,
                                double *a, double *c, double *d)
  {
    while (nd > 0 && den[0] == 0) { den++; nd--; }
    while (nn > 0 && num[0] == 0) { num++; nn--; }
    if (nd <= 0)
      return -1;
    int n = nd - 1;
    if (nn > nd)
      return -1;
    double lead = den[0];
    /* pad numerator to n+1 coefficients */
    double b0 = 0;
    for (int i = 0; i <= n; i++)
      {
        int jn = i - (nd - nn);          /* index into num */
        double bi = (jn >= 0) ? num[jn] / lead : 0;
        if (i == 0)
          b0 = bi;
        else
          {
            a[i - 1] = den[i] / lead;
            c[i - 1] = bi;
          }
      }
    for (int i = 0; i < n; i++)
      c[i] -= a[i] * b0;
    *d = b0;
    return n;
  }
}

#endif
