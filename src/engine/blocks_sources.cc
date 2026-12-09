/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * blocks_sources.cc : signal sources (no inputs).
 */
#include "blocks_common.h"

namespace peico
{
  static const double HUGEV = 1e300;

  /* ---- Constant: rp = value(s) ------------------------------------- */
  static void const_prew (Block *b) { b->out_w[0] = b->nrp > 0 ? b->nrp : 1; }
  static void const_out (Block *b, double)
  {
    for (int j = 0; j < b->out_w[0]; j++)
      b->y[0][j] = b->nrp > 0 ? b->rp[j] : 0;
  }
  extern const Kernel K_const =
    { "const", const_prew, 0, 0, const_out, 0, 0, 0, KF_NONE };

  /* tolerance used to decide that a time lies on a discontinuity */
  static inline double ttol (double t) { return 1e-9 * (fabs (t) + 1); }

  /* ---- Step: rp = [tstep, before, after] --------------------------- */
  /* Major step: right limit (the new value from tstep on).  Minor step
     exactly at tstep: left limit, because the solver is integrating the
     interval that ends at tstep.                                       */
  static void one_prew (Block *b) { b->out_w[0] = 1; }
  static void step_out (Block *b, double t)
  {
    double ts = b->rp[0], e = ttol (ts);
    int after = b->sim->major ? (t >= ts - e) : (t > ts + e);
    b->y[0][0] = after ? b->rp[2] : b->rp[1];
  }
  static double step_break (Block *b, double t)
  {
    return t < b->rp[0] ? b->rp[0] : HUGEV;
  }
  extern const Kernel K_step =
    { "step", one_prew, 0, 0, step_out, 0, 0, step_break, KF_NONE };

  /* ---- Ramp: rp = [slope, tstart, y0] ------------------------------ */
  static void ramp_out (Block *b, double t)
  {
    double tt = t - b->rp[1];
    b->y[0][0] = b->rp[2] + (tt > 0 ? b->rp[0] * tt : 0);
  }
  static double ramp_break (Block *b, double t)
  {
    return t < b->rp[1] ? b->rp[1] : HUGEV;
  }
  extern const Kernel K_ramp =
    { "ramp", one_prew, 0, 0, ramp_out, 0, 0, ramp_break, KF_NONE };

  /* ---- Sine: rp = [amplitude, omega (rad/s), phase (rad), bias] ---- */
  static void sine_out (Block *b, double t)
  {
    b->y[0][0] = b->rp[3] + b->rp[0] * sin (b->rp[1] * t + b->rp[2]);
  }
  extern const Kernel K_sine =
    { "sine", one_prew, 0, 0, sine_out, 0, 0, 0, KF_NONE };

  /* ---- Pulse: rp = [amplitude, period, duty (%), delay] ------------ */
  static void pulse_out (Block *b, double t)
  {
    double A = b->rp[0], P = b->rp[1], D = b->rp[2] / 100.0, d = b->rp[3];
    double e = ttol (t);
    int major = b->sim->major;
    /* before the delay; at t = d a minor step takes the left limit (0) */
    if (P <= 0 || (major ? t < d - e : t <= d + e))
      {
        b->y[0][0] = 0;
        return;
      }
    double ph = fmod (t - d, P);
    if (ph < 0)
      ph = 0;
    int on;
    if (major)
      {
        /* on an edge: value that starts there */
        if (P - ph < e)
          ph = 0;
        on = ph < D * P - e;
      }
    else
      {
        /* on an edge: value of the interval that ends there */
        if (ph < e)
          ph = P;
        on = ph <= D * P + e;
      }
    b->y[0][0] = on ? A : 0;
  }
  static double pulse_break (Block *b, double t)
  {
    double P = b->rp[1], W = b->rp[2] / 100.0 * b->rp[1], d = b->rp[3];
    if (P <= 0)
      return HUGEV;
    if (t < d)
      return d;
    double k = floor ((t - d) / P + 1e-12);
    double e1 = d + k * P + W, e2 = d + (k + 1) * P;
    return (e1 > t * (1 + 1e-15) + 1e-15) ? e1 : e2;
  }
  extern const Kernel K_pulse =
    { "pulse", one_prew, 0, 0, pulse_out, 0, 0, pulse_break, KF_NONE };

  /* ---- Clock: y = t ------------------------------------------------ */
  static void clock_out (Block *b, double t) { b->y[0][0] = t; }
  extern const Kernel K_clock =
    { "clock", one_prew, 0, 0, clock_out, 0, 0, 0, KF_NONE };

  /* ---- Gaussian noise (discrete): rp = [mean, std, seed] ----------- */
  /* xorshift64* generator + Box-Muller.  Reproducible for a seed.     */
  static unsigned long long rng_next (double *w)
  {
    unsigned long long s;
    memcpy (&s, w, sizeof s);
    s ^= s >> 12;
    s ^= s << 25;
    s ^= s >> 27;
    memcpy (w, &s, sizeof s);
    return s * 2685821657736338717ULL;
  }
  static double rng_uniform (double *w)
  {
    /* 53 random bits -> (0,1) */
    return ((double) (rng_next (w) >> 11) + 0.5) * (1.0 / 9007199254740992.0);
  }
  static int noise_setup (Block *b)
  {
    b->out_w[0] = 1;
    b->nw = 1;
    if (b->Ts <= 0)
      return blk_fail (b, "the sample time must be positive");
    return 0;
  }
  static void noise_init (Block *b)
  {
    unsigned long long s = (unsigned long long) (b->rp[2] > 0 ? b->rp[2] : 1);
    s = s * 0x9E3779B97F4A7C15ULL + 0x632BE59BD9B4E019ULL;
    if (! s)
      s = 1;
    memcpy (b->w, &s, sizeof s);
  }
  static void noise_out (Block *b, double)
  {
    double u1 = rng_uniform (b->w), u2 = rng_uniform (b->w);
    double g = sqrt (-2.0 * log (u1)) * cos (6.283185307179586 * u2);
    b->y[0][0] = b->rp[0] + b->rp[1] * g;
  }
  extern const Kernel K_noise =
    { "noise", one_prew, noise_setup, noise_init, noise_out, 0, 0, 0,
      KF_NONE };

  /* ---- From workspace: rp = [n, w, t(1..n), data(n x w row major)] - */
  /* Linear interpolation, values held outside the time range.        */
  static void fromws_prew (Block *b)
  {
    b->out_w[0] = b->nrp >= 2 ? (int) b->rp[1] : 1;
  }
  static int fromws_setup (Block *b)
  {
    int n = (int) b->rp[0], w = (int) b->rp[1];
    if (n < 1 || w < 1 || b->nrp != 2 + n + n * w)
      return blk_fail (b, "invalid data: use a time column and one data "
                       "row per time");
    for (int i = 1; i < n; i++)
      if (b->rp[2 + i] < b->rp[1 + i])
        return blk_fail (b, "time must be non decreasing");
    b->out_w[0] = w;
    b->nw = 1;               /* cached index */
    return 0;
  }
  static void fromws_out (Block *b, double t)
  {
    int n = (int) b->rp[0], w = (int) b->rp[1];
    const double *T = b->rp + 2, *Y = b->rp + 2 + n;
    double *y = b->y[0];
    if (t <= T[0] || n == 1)
      {
        memcpy (y, Y, sizeof (double) * w);
        return;
      }
    if (t >= T[n - 1])
      {
        memcpy (y, Y + (n - 1) * w, sizeof (double) * w);
        return;
      }
    int i = (int) b->w[0];
    if (i < 0 || i > n - 2) i = 0;
    while (i > 0 && T[i] > t) i--;
    while (i < n - 2 && T[i + 1] <= t) i++;
    b->w[0] = i;
    double dt = T[i + 1] - T[i];
    double a = dt > 0 ? (t - T[i]) / dt : 1;
    for (int j = 0; j < w; j++)
      y[j] = Y[i * w + j] + a * (Y[(i + 1) * w + j] - Y[i * w + j]);
  }
  static double fromws_break (Block *b, double t)
  {
    int n = (int) b->rp[0];
    const double *T = b->rp + 2;
    int i = (int) b->w[0];
    if (i < 0 || i > n - 1) i = 0;
    while (i > 0 && T[i] > t) i--;
    while (i < n && T[i] <= t) i++;
    return i < n ? T[i] : HUGEV;
  }
  extern const Kernel K_fromws =
    { "fromws", fromws_prew, fromws_setup, 0, fromws_out, 0, 0,
      fromws_break, KF_NONE };
}
