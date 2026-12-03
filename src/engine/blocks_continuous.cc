/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * blocks_continuous.cc : continuous-time dynamic blocks.
 */
#include "blocks_common.h"

namespace peico
{
  /* ---- Integrator: rp = [lower, upper, ic...] ----------------------- */
  static void integ_prew (Block *b)
  {
    int nic = b->nrp - 2;
    if (nic > 1)
      b->out_w[0] = nic;
  }
  static int integ_setup (Block *b)
  {
    int nic = b->nrp - 2, w = b->in_w[0];
    if (nic < 1)
      return blk_fail (b, "missing initial condition");
    if (nic > 1 && nic != w)
      return blk_fail (b, "initial condition has %d elements but the input "
                       "has width %d", nic, w);
    if (b->rp[0] > b->rp[1])
      return blk_fail (b, "lower limit is greater than upper limit");
    b->out_w[0] = w;
    b->nx = w;
    b->feedthrough = 0;
    return 0;
  }
  static void integ_init (Block *b)
  {
    int nic = b->nrp - 2;
    for (int j = 0; j < b->nx; j++)
      b->x[j] = clampd (b->rp[2 + (nic > 1 ? j : 0)], b->rp[0], b->rp[1]);
  }
  static void integ_out (Block *b, double)
  {
    double lo = b->rp[0], hi = b->rp[1];
    for (int j = 0; j < b->nx; j++)
      b->y[0][j] = clampd (b->x[j], lo, hi);
  }
  static void integ_deriv (Block *b, double)
  {
    double lo = b->rp[0], hi = b->rp[1];
    const double *u = b->u[0];
    for (int j = 0; j < b->nx; j++)
      {
        double d = u[j], x = b->x[j];
        if ((x >= hi && d > 0) || (x <= lo && d < 0))
          d = 0;
        b->dx[j] = d;
      }
  }
  extern const Kernel K_integrator =
    { "integrator", integ_prew, integ_setup, integ_init, integ_out,
      integ_deriv, 0, 0, KF_DEFAULT_W1 };

  /* ---- Derivative (filtered): rp = [tau];  s/(tau s + 1) ------------ */
  static int der_setup (Block *b)
  {
    if (! (b->rp[0] > 0))
      return blk_fail (b, "the time constant must be positive");
    b->out_w[0] = b->in_w[0];
    b->nx = b->in_w[0];
    b->nw = 1;
    b->feedthrough = 1;
    return 0;
  }
  static void der_out (Block *b, double)
  {
    double tau = b->rp[0];
    const double *u = b->u[0];
    if (b->w[0] == 0)     /* start without an artificial spike */
      {
        for (int j = 0; j < b->nx; j++)
          b->x[j] = u[j];
        b->w[0] = 1;
      }
    for (int j = 0; j < b->nx; j++)
      b->y[0][j] = (u[j] - b->x[j]) / tau;
  }
  static void der_deriv (Block *b, double)
  {
    double tau = b->rp[0];
    for (int j = 0; j < b->nx; j++)
      b->dx[j] = (b->u[0][j] - b->x[j]) / tau;
  }
  extern const Kernel K_derivative =
    { "derivative", 0, der_setup, 0, der_out, der_deriv, 0, 0, KF_DEFAULT_W1 };

  /* ---- Transfer function: rp = [nn, nd, num..., den...] ------------- */
  /* Applied independently to every element of the input.
     w = [a(1..n), c(1..n), d]                                         */
  static int tf_common_setup (Block *b, int off, int discrete)
  {
    int nn = (int) b->rp[off], nd = (int) b->rp[off + 1];
    if (nn < 1 || nd < 1 || b->nrp != off + 2 + nn + nd)
      return blk_fail (b, "invalid numerator/denominator");
    double a[64], c[64], d;
    if (nd > 64)
      return blk_fail (b, "order is too high (max 63)");
    int n = tf_realize (b->rp + off + 2, nn, b->rp + off + 2 + nn, nd,
                        a, c, &d);
    if (n < 0)
      return blk_fail (b, "the transfer function must be proper "
                       "(numerator degree <= denominator degree) and the "
                       "denominator non zero");
    int w = b->in_w[0];
    b->out_w[0] = w;
    if (discrete) b->nd = n * w; else b->nx = n * w;
    b->nw = 2 * nd + 2;     /* room for tf_store before compaction */
    b->feedthrough = d != 0;
    return n;
  }
  static void tf_store (Block *b, int off)
  {
    int nn = (int) b->rp[off], nd = (int) b->rp[off + 1];
    double d = 0;
    int n = tf_realize (b->rp + off + 2, nn, b->rp + off + 2 + nn, nd,
                        b->w + 1, b->w + 1 + (nd - 1), &d);
    /* w[0] = n, w[1..n] = a, w[n+1..2n] = c, w[2n+1] = d.  The realize
       call above used stride nd-1 >= n; compact it if leading den zeros
       reduced the order.                                               */
    if (n != nd - 1)
      for (int i = 0; i < n; i++)
        b->w[1 + n + i] = b->w[1 + (nd - 1) + i];
    b->w[0] = n;
    b->w[2 * n + 1] = d;
  }
  static int tf_setup (Block *b)
  {
    int n = tf_common_setup (b, 0, 0);
    return n < 0 ? -1 : 0;
  }
  static void tf_init (Block *b) { tf_store (b, 0); }

  /* y = c x + d u  for every channel (x stored channel after channel) */
  static void tf_y (Block *b, const double *x)
  {
    int n = (int) b->w[0];
    const double *c = b->w + 1 + n;
    double d = b->w[2 * n + 1];
    for (int j = 0; j < b->out_w[0]; j++)
      {
        const double *xj = x + j * n;
        double acc = d * b->u[0][j];
        for (int i = 0; i < n; i++)
          acc += c[i] * xj[i];
        b->y[0][j] = acc;
      }
  }
  static void tf_out (Block *b, double) { tf_y (b, b->x); }
  static void tf_deriv (Block *b, double)
  {
    int n = (int) b->w[0];
    const double *a = b->w + 1;
    for (int j = 0; j < b->out_w[0]; j++)
      {
        const double *x = b->x + j * n;
        double *dx = b->dx + j * n;
        double acc = b->u[0][j];
        for (int i = 0; i < n; i++)
          acc -= a[i] * x[i];
        for (int i = n - 1; i > 0; i--)
          dx[i] = x[i - 1];
        if (n > 0)
          dx[0] = acc;
      }
  }
  extern const Kernel K_tf =
    { "tf", 0, tf_setup, tf_init, tf_out, tf_deriv, 0, 0, KF_DEFAULT_W1 };

  /* ---- State space ---------------------------------------------------
     rp = [n, m, p, A (n x n), B (n x m), C (p x n), D (p x m), x0 (n)]
     all row major.  ip = [k, w1 .. wk]: the inputs are concatenated
     (k input ports, total width m).  Shared with the discrete version.  */
  int ss_setup_common (Block *b, int off)
  {
    if (b->nrp < off + 3)
      return blk_fail (b, "invalid state space data");
    int n = (int) b->rp[off], m = (int) b->rp[off + 1], p = (int) b->rp[off + 2];
    if (n < 0 || m < 0 || p < 1
        || b->nrp != off + 3 + n * n + n * m + p * n + p * m + n)
      return blk_fail (b, "matrix sizes are not consistent (A nxn, B nxm, "
                       "C pxn, D pxm, x0 n)");
    int tot = 0;
    for (int k = 0; k < b->nin; k++)
      tot += b->in_w[k];
    if (tot != m)
      return blk_fail (b, "the inputs have total width %d but B has %d "
                       "columns", tot, m);
    b->out_w[0] = p;
    const double *D = b->rp + off + 3 + n * n + n * m + p * n;
    b->feedthrough = 0;
    for (int i = 0; i < p * m; i++)
      if (D[i] != 0)
        b->feedthrough = 1;
    b->nw = m + n;           /* scratch: concatenated u, new state */
    return n;
  }
  static void gather_u (Block *b, double *u)
  {
    for (int k = 0; k < b->nin; k++)
      {
        memcpy (u, b->u[k], sizeof (double) * b->in_w[k]);
        u += b->in_w[k];
      }
  }
  /* y = C x + D u */
  void ss_output_common (Block *b, int off, const double *x)
  {
    int n = (int) b->rp[off], m = (int) b->rp[off + 1], p = (int) b->rp[off + 2];
    const double *C = b->rp + off + 3 + n * n + n * m;
    const double *D = C + p * n;
    double *u = b->w;
    if (b->feedthrough)
      gather_u (b, u);
    for (int i = 0; i < p; i++)
      {
        double acc = 0;
        for (int j = 0; j < n; j++)
          acc += C[i * n + j] * x[j];
        if (b->feedthrough)
          for (int j = 0; j < m; j++)
            acc += D[i * m + j] * u[j];
        b->y[0][i] = acc;
      }
  }
  /* r = A x + B u */
  void ss_dyn_common (Block *b, int off, const double *x, double *r)
  {
    int n = (int) b->rp[off], m = (int) b->rp[off + 1];
    const double *A = b->rp + off + 3, *B = A + n * n;
    double *u = b->w;
    gather_u (b, u);
    for (int i = 0; i < n; i++)
      {
        double acc = 0;
        for (int j = 0; j < n; j++)
          acc += A[i * n + j] * x[j];
        for (int j = 0; j < m; j++)
          acc += B[i * m + j] * u[j];
        r[i] = acc;
      }
  }
  static int ss_setup (Block *b)
  {
    int n = ss_setup_common (b, 0);
    if (n < 0) return -1;
    b->nx = n;
    return 0;
  }
  static void ss_prew (Block *b)
  {
    if (b->nrp >= 3 && b->rp[2] >= 1)
      b->out_w[0] = (int) b->rp[2];
  }
  static void ss_init (Block *b)
  {
    int n = (int) b->rp[0], m = (int) b->rp[1], p = (int) b->rp[2];
    const double *x0 = b->rp + 3 + n * n + n * m + p * n + p * m;
    for (int i = 0; i < n; i++)
      b->x[i] = x0[i];
  }
  static void ss_out (Block *b, double) { ss_output_common (b, 0, b->x); }
  static void ss_deriv (Block *b, double) { ss_dyn_common (b, 0, b->x, b->dx); }
  extern const Kernel K_ss =
    { "ss", ss_prew, ss_setup, ss_init, ss_out, ss_deriv, 0, 0, KF_NONE };

  /* ---- PID with derivative filter, saturation and anti-windup -------
     rp = [Kp, Ki, Kd, N, umin, umax, Kb, xi0]
       v  = Kp e + xi + Kd N (e - xf)
       y  = sat(v)
       xi'= Ki e + Kb (y - v)          (back-calculation anti-windup)
       xf'= N (e - xf)                 (i.e. D(s) = Kd N s / (s + N))   */
  static int pid_setup (Block *b)
  {
    if (b->nrp < 8)
      return blk_fail (b, "invalid parameters");
    if (b->rp[2] != 0 && ! (b->rp[3] > 0))
      return blk_fail (b, "the derivative filter coefficient N must be "
                       "positive");
    if (b->rp[4] > b->rp[5])
      return blk_fail (b, "lower limit is greater than upper limit");
    int w = b->in_w[0];
    b->out_w[0] = w;
    b->nx = 2 * w;
    b->feedthrough = (b->rp[0] != 0 || b->rp[2] != 0);
    return 0;
  }
  static void pid_init (Block *b)
  {
    int w = b->out_w[0];
    for (int j = 0; j < w; j++)
      b->x[j] = b->rp[7];
  }
  static inline double pid_v (const Block *b, int j, double e)
  {
    int w = b->out_w[0];
    double Kp = b->rp[0], Kd = b->rp[2], N = b->rp[3];
    double v = Kp * e + b->x[j];
    if (Kd != 0)
      v += Kd * N * (e - b->x[w + j]);
    return v;
  }
  static void pid_out (Block *b, double)
  {
    for (int j = 0; j < b->out_w[0]; j++)
      b->y[0][j] = clampd (pid_v (b, j, b->u[0][j]), b->rp[4], b->rp[5]);
  }
  static void pid_deriv (Block *b, double)
  {
    int w = b->out_w[0];
    double Ki = b->rp[1], Kd = b->rp[2], N = b->rp[3], Kb = b->rp[6];
    for (int j = 0; j < w; j++)
      {
        double e = b->u[0][j];
        double v = pid_v (b, j, e);
        double y = clampd (v, b->rp[4], b->rp[5]);
        b->dx[j] = Ki * e + Kb * (y - v);
        b->dx[w + j] = Kd != 0 ? N * (e - b->x[w + j]) : 0;
      }
  }
  extern const Kernel K_pid =
    { "pid", 0, pid_setup, pid_init, pid_out, pid_deriv, 0, 0, KF_DEFAULT_W1 };

  /* used by blocks_discrete.cc */
  int  tf_setup_discrete (Block *b) { return tf_common_setup (b, 0, 1) < 0 ? -1 : 0; }
  void tf_store_discrete (Block *b) { tf_store (b, 0); }
}
