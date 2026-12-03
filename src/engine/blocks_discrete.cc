/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * blocks_discrete.cc : discrete-time blocks.
 *
 * Semantics (same as most block diagram tools):
 *   at each sample hit t_k:  y_k = g(xd_k, u_k)   (output, then held)
 *                            xd_{k+1} = h(xd_k, u_k)
 * The sample time is the block's Ts (set by the Octave side).
 */
#include "blocks_common.h"

namespace peico
{
  int  ss_setup_common (Block *b, int off);
  void ss_output_common (Block *b, int off, const double *x);
  void ss_dyn_common (Block *b, int off, const double *x, double *r);
  int  tf_setup_discrete (Block *b);
  void tf_store_discrete (Block *b);

  static int need_ts (Block *b)
  {
    if (! (b->Ts > 0))
      return blk_fail (b, "the sample time must be positive");
    return 0;
  }

  /* ---- Unit delay: rp = [ic...];  y_k = u_{k-1} --------------------- */
  static void ud_prew (Block *b)
  {
    if (b->nrp > 1)
      b->out_w[0] = b->nrp;
  }
  static int ud_setup (Block *b)
  {
    if (need_ts (b)) return -1;
    int w = b->in_w[0];
    if (b->nrp < 1)
      return blk_fail (b, "missing initial condition");
    if (b->nrp > 1 && b->nrp != w)
      return blk_fail (b, "initial condition has %d elements but the input "
                       "has width %d", b->nrp, w);
    b->out_w[0] = w;
    b->nd = w;
    return 0;
  }
  static void ud_init (Block *b)
  {
    for (int j = 0; j < b->nd; j++)
      b->xd[j] = b->rp[b->nrp > 1 ? j : 0];
  }
  static void ud_out (Block *b, double)
  {
    memcpy (b->y[0], b->xd, sizeof (double) * b->nd);
  }
  static void ud_update (Block *b, double)
  {
    memcpy (b->xd, b->u[0], sizeof (double) * b->nd);
  }
  extern const Kernel K_unitdelay =
    { "unitdelay", ud_prew, ud_setup, ud_init, ud_out, 0, ud_update, 0,
      KF_DEFAULT_W1 };

  /* ---- Zero-order hold ---------------------------------------------- */
  static int zoh_setup (Block *b)
  {
    if (need_ts (b)) return -1;
    b->out_w[0] = b->in_w[0];
    b->feedthrough = 1;
    return 0;
  }
  static void zoh_out (Block *b, double)
  {
    memcpy (b->y[0], b->u[0], sizeof (double) * b->out_w[0]);
  }
  extern const Kernel K_zoh =
    { "zoh", 0, zoh_setup, 0, zoh_out, 0, 0, 0, KF_NONE };

  /* ---- Discrete transfer function (descending powers of z) ---------- */
  static int dtf_setup (Block *b)
  {
    if (need_ts (b)) return -1;
    return tf_setup_discrete (b);
  }
  static void dtf_init (Block *b) { tf_store_discrete (b); }
  static void dtf_out (Block *b, double)
  {
    int n = (int) b->w[0];
    const double *c = b->w + 1 + n;
    double d = b->w[2 * n + 1];
    for (int j = 0; j < b->out_w[0]; j++)
      {
        const double *x = b->xd + j * n;
        double acc = d * b->u[0][j];
        for (int i = 0; i < n; i++)
          acc += c[i] * x[i];
        b->y[0][j] = acc;
      }
  }
  static void dtf_update (Block *b, double)
  {
    int n = (int) b->w[0];
    const double *a = b->w + 1;
    for (int j = 0; j < b->out_w[0]; j++)
      {
        double *x = b->xd + j * n;
        double acc = b->u[0][j];
        for (int i = 0; i < n; i++)
          acc -= a[i] * x[i];
        for (int i = n - 1; i > 0; i--)
          x[i] = x[i - 1];
        if (n > 0)
          x[0] = acc;
      }
  }
  extern const Kernel K_dtf =
    { "dtf", 0, dtf_setup, dtf_init, dtf_out, 0, dtf_update, 0, KF_DEFAULT_W1 };

  /* ---- Discrete state space (same layout as "ss") ------------------- */
  static void dss_prew (Block *b)
  {
    if (b->nrp >= 3 && b->rp[2] >= 1)
      b->out_w[0] = (int) b->rp[2];
  }
  static int dss_setup (Block *b)
  {
    if (need_ts (b)) return -1;
    int n = ss_setup_common (b, 0);
    if (n < 0) return -1;
    b->nd = n;
    return 0;
  }
  static void dss_init (Block *b)
  {
    int n = (int) b->rp[0], m = (int) b->rp[1], p = (int) b->rp[2];
    const double *x0 = b->rp + 3 + n * n + n * m + p * n + p * m;
    for (int i = 0; i < n; i++)
      b->xd[i] = x0[i];
  }
  static void dss_out (Block *b, double) { ss_output_common (b, 0, b->xd); }
  static void dss_update (Block *b, double)
  {
    int n = (int) b->rp[0], m = (int) b->rp[1];
    double *xn = b->w + m;     /* scratch after the gathered input */
    ss_dyn_common (b, 0, b->xd, xn);
    memcpy (b->xd, xn, sizeof (double) * n);
  }
  extern const Kernel K_dss =
    { "dss", dss_prew, dss_setup, dss_init, dss_out, 0, dss_update, 0,
      KF_NONE };

  /* ---- Discrete PID: rp = [Kp, Ki, Kd, N, umin, umax, Kb, xi0] -------
     forward Euler for the integral and the derivative filter:
       D_k     = Kd N (e_k - xf_k)
       v_k     = Kp e_k + xi_k + D_k,     y_k = sat(v_k)
       xi_{k+1}= xi_k + Ts (Ki e_k + Kb (y_k - v_k))
       xf_{k+1}= xf_k + Ts N (e_k - xf_k)     (stable for N Ts < 2)    */
  static int dpid_setup (Block *b)
  {
    if (need_ts (b)) return -1;
    if (b->nrp < 8)
      return blk_fail (b, "invalid parameters");
    if (b->rp[2] != 0 && ! (b->rp[3] > 0))
      return blk_fail (b, "the derivative filter coefficient N must be "
                       "positive");
    if (b->rp[2] != 0 && b->rp[3] * b->Ts >= 2)
      return blk_fail (b, "N*Ts must be smaller than 2 (filter unstable)");
    int w = b->in_w[0];
    b->out_w[0] = w;
    b->nd = 2 * w;
    b->nw = w;               /* last unsaturated v */
    b->feedthrough = (b->rp[0] != 0 || b->rp[2] != 0);
    return 0;
  }
  static void dpid_init (Block *b)
  {
    for (int j = 0; j < b->out_w[0]; j++)
      b->xd[j] = b->rp[7];
  }
  static void dpid_out (Block *b, double)
  {
    int w = b->out_w[0];
    double Kp = b->rp[0], Kd = b->rp[2], N = b->rp[3];
    for (int j = 0; j < w; j++)
      {
        double e = b->u[0][j];
        double v = Kp * e + b->xd[j];
        if (Kd != 0)
          v += Kd * N * (e - b->xd[w + j]);
        b->w[j] = v;
        b->y[0][j] = clampd (v, b->rp[4], b->rp[5]);
      }
  }
  static void dpid_update (Block *b, double)
  {
    int w = b->out_w[0];
    double Ki = b->rp[1], Kd = b->rp[2], N = b->rp[3], Kb = b->rp[6];
    double Ts = b->Ts;
    for (int j = 0; j < w; j++)
      {
        double e = b->u[0][j];
        double v = b->w[j], y = b->y[0][j];
        b->xd[j] += Ts * (Ki * e + Kb * (y - v));
        if (Kd != 0)
          b->xd[w + j] += Ts * N * (e - b->xd[w + j]);
      }
  }
  extern const Kernel K_dpid =
    { "dpid", 0, dpid_setup, dpid_init, dpid_out, 0, dpid_update, 0,
      KF_DEFAULT_W1 };

  /* ---- Discrete integrator (forward Euler): rp = [K, ic] ------------ */
  static int dint_setup (Block *b)
  {
    if (need_ts (b)) return -1;
    b->out_w[0] = b->in_w[0];
    b->nd = b->in_w[0];
    return 0;
  }
  static void dint_init (Block *b)
  {
    for (int j = 0; j < b->nd; j++)
      b->xd[j] = b->rp[1];
  }
  static void dint_update (Block *b, double)
  {
    for (int j = 0; j < b->nd; j++)
      b->xd[j] += b->rp[0] * b->Ts * b->u[0][j];
  }
  extern const Kernel K_dintegrator =
    { "dintegrator", 0, dint_setup, dint_init, ud_out, 0, dint_update, 0,
      KF_DEFAULT_W1 };
}
