/*
 * Peico - standalone tests of the simulation engine (no Octave needed).
 * SPDX-License-Identifier: MIT
 *
 *   g++ -O2 -I../engine test_engine.cc ../engine/[a-z]*.cc -o test_engine
 *   ./test_engine
 */
#include <cmath>
#include <cstdio>
#include <cstring>
#include <ctime>
#include "peico_engine.h"

using namespace peico;

static int nfail = 0, npass = 0;

static void check (bool ok, const char *what, double got = 0, double want = 0)
{
  if (ok) { npass++; printf ("  ok    %s\n", what); }
  else { nfail++; printf ("  FAIL  %s (got %.10g, want %.10g)\n", what, got, want); }
}

static void blk (Sim &S, int i, const char *k, const char *name, int nin,
                 int nout, const double *rp, int nrp, const int *ip = 0,
                 int nip = 0, double Ts = 0)
{
  S.set_block (i, k, name, nin, nout, rp, nrp, ip, nip, Ts);
}

static double last (Sim &S, int b, int j = 0)
{
  Recorder &r = S.blocks[b].rec;
  if (r.n == 0) return NAN;
  return r.y[(r.n - 1) * r.w + j];
}

static double at_time (Sim &S, int b, double t, int j = 0)
{
  Recorder &r = S.blocks[b].rec;
  if (r.n == 0) return NAN;
  long best = 0;
  for (long i = 0; i < r.n; i++)
    if (fabs (r.t[i] - t) < fabs (r.t[best] - t)) best = i;
  return r.y[best * r.w + j];
}

/* first order lag 1/(s+1) driven by a unit step at t=0 */
static void test_first_order (int solver, const char *label)
{
  Sim S;
  S.create (3);
  double st[] = { 0, 0, 1 };
  blk (S, 0, "step", "Step", 0, 1, st, 3);
  double tf[] = { 1, 2, 1, 1, 1 };       /* num=[1], den=[1 1] */
  blk (S, 1, "tf", "Lag", 1, 1, tf, 5);
  int dec[] = { 1 };
  blk (S, 2, "toworkspace", "y", 1, 0, 0, 0, dec, 1);
  S.connect (0, 0, 1, 0);
  S.connect (1, 0, 2, 0);
  Options o;
  o.solver = solver; o.tstop = 5; o.h = 0.01; o.rtol = 1e-8; o.atol = 1e-10;
  if (S.compile () || S.run (o)) { printf ("%s\n", S.err); check (false, label); return; }
  double want = 1 - exp (-5.0), got = last (S, 2);
  char msg[128];
  snprintf (msg, sizeof msg, "%s: 1/(s+1) step, y(5)", label);
  check (fabs (got - want) < 1e-6, msg, got, want);
}

int main ()
{
  setvbuf (stdout, 0, _IONBF, 0);
  printf ("Peico engine tests\n");

  /* 1. integrator of a constant */
  {
    Sim S; S.create (3);
    double c[] = { 2 };
    blk (S, 0, "const", "C", 0, 1, c, 1);
    double ig[] = { -1e300, 1e300, 1 };
    blk (S, 1, "integrator", "Int", 1, 1, ig, 3);
    blk (S, 2, "toworkspace", "y", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (1, 0, 2, 0);
    Options o; o.solver = SOLVER_EULER; o.tstop = 10; o.h = 0.1;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    check (! r && fabs (last (S, 2) - 21) < 1e-9, "integrator: 1 + 2t at t=10",
           last (S, 2), 21);
  }

  test_first_order (SOLVER_RK4, "rk4");
  test_first_order (SOLVER_DOPRI45, "dopri45");
  test_first_order (SOLVER_RK23, "rk23");

  /* 2. harmonic oscillator x'' = -x with two integrators and a gain */
  {
    Sim S; S.create (4);
    double i1[] = { -1e300, 1e300, 0 };   /* v */
    double i2[] = { -1e300, 1e300, 1 };   /* x */
    double g[] = { 1, 1, -1 };
    blk (S, 0, "integrator", "V", 1, 1, i1, 3);
    blk (S, 1, "integrator", "X", 1, 1, i2, 3);
    blk (S, 2, "gain", "K", 1, 1, g, 3);
    blk (S, 3, "toworkspace", "x", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (1, 0, 2, 0); S.connect (2, 0, 0, 0);
    S.connect (1, 0, 3, 0);
    Options o; o.solver = SOLVER_DOPRI45; o.tstop = 100; o.rtol = 1e-9; o.atol = 1e-12;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    check (! r && fabs (last (S, 3) - cos (100.0)) < 1e-6,
           "oscillator dopri45: x(100) = cos(100)", last (S, 3), cos (100.0));
  }

  /* 3. PID loop: zero steady-state error with integral action */
  {
    Sim S; S.create (5);
    double st[] = { 0, 0, 1 };
    int sg[] = { 1, -1 };
    double pid[] = { 2, 1, 0.5, 100, -1e300, 1e300, 0, 0 };
    double tf[] = { 1, 3, 1, 1, 2, 1 };   /* 1/(s^2+2s+1) */
    blk (S, 0, "step", "Ref", 0, 1, st, 3);
    blk (S, 1, "sum", "Err", 2, 1, 0, 0, sg, 2);
    blk (S, 2, "pid", "PID", 1, 1, pid, 8);
    blk (S, 3, "tf", "Plant", 1, 1, tf, 6);
    blk (S, 4, "toworkspace", "y", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (3, 0, 1, 1); S.connect (1, 0, 2, 0);
    S.connect (2, 0, 3, 0); S.connect (3, 0, 4, 0);
    Options o; o.solver = SOLVER_DOPRI45; o.tstop = 40;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    check (! r && fabs (last (S, 4) - 1) < 1e-3, "PID loop settles at the "
           "reference", last (S, 4), 1);
  }

  /* 4. algebraic loop detection */
  {
    Sim S; S.create (3);
    double c[] = { 1 }, g[] = { 1, 1, 0.5 };
    int sg[] = { 1, -1 };
    blk (S, 0, "const", "C", 0, 1, c, 1);
    blk (S, 1, "sum", "S", 2, 1, 0, 0, sg, 2);
    blk (S, 2, "gain", "G", 1, 1, g, 3);
    S.connect (0, 0, 1, 0); S.connect (2, 0, 1, 1); S.connect (1, 0, 2, 0);
    int r = S.compile ();
    printf ("        message: %s\n", S.err);
    check (r != 0 && strstr (S.err, "Algebraic loop"), "algebraic loop is detected");
  }

  /* 5. dimension mismatch */
  {
    Sim S; S.create (3);
    double a[] = { 1, 2 }, b[] = { 1, 2, 3 };
    int sg[] = { 1, 1 };
    blk (S, 0, "const", "A", 0, 1, a, 2);
    blk (S, 1, "const", "B", 0, 1, b, 3);
    blk (S, 2, "sum", "S", 2, 1, 0, 0, sg, 2);
    S.connect (0, 0, 2, 0); S.connect (1, 0, 2, 1);
    int r = S.compile ();
    printf ("        message: %s\n", S.err);
    check (r != 0 && strstr (S.err, "widths"), "width mismatch is detected");
  }

  /* 6. unconnected input */
  {
    Sim S; S.create (1);
    double g[] = { 1, 1, 2 };
    blk (S, 0, "gain", "G", 1, 1, g, 3);
    int r = S.compile ();
    check (r != 0 && strstr (S.err, "not connected"), "unconnected input is detected");
  }

  /* 7. discrete counter: y_{k+1} = y_k + 1 with a unit delay, Ts = 0.5 */
  {
    Sim S; S.create (4);
    double one[] = { 1 }, ic[] = { 0 };
    int sg[] = { 1, 1 };
    blk (S, 0, "const", "One", 0, 1, one, 1);
    blk (S, 1, "sum", "S", 2, 1, 0, 0, sg, 2);
    blk (S, 2, "unitdelay", "Z", 1, 1, ic, 1, 0, 0, 0.5);
    blk (S, 3, "toworkspace", "y", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (2, 0, 1, 1); S.connect (1, 0, 2, 0);
    S.connect (2, 0, 3, 0);
    Options o; o.solver = SOLVER_DOPRI45; o.tstop = 10;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    check (! r && last (S, 3) == 20, "discrete counter: 20 samples in 10 s",
           last (S, 3), 20);
  }

  /* 8. hybrid: integrator of a ZOH-sampled constant ramp, fixed and variable */
  for (int sv = 0; sv < 2; sv++)
    {
      Sim S; S.create (4);
      double clk[] = { 0 };
      double ig[] = { -1e300, 1e300, 0 };
      blk (S, 0, "clock", "t", 0, 1, clk, 0);
      blk (S, 1, "zoh", "ZOH", 1, 1, 0, 0, 0, 0, 1.0);
      blk (S, 2, "integrator", "I", 1, 1, ig, 3);
      blk (S, 3, "toworkspace", "y", 1, 0, 0, 0);
      S.connect (0, 0, 1, 0); S.connect (1, 0, 2, 0); S.connect (2, 0, 3, 0);
      Options o; o.solver = sv ? SOLVER_DOPRI45 : SOLVER_RK4; o.tstop = 4; o.h = 0.1;
      int r = S.compile () || S.run (o);
      if (r) printf ("%s\n", S.err);
      /* integral of floor(t) on [0,4] = 0+1+2+3 = 6 */
      check (! r && fabs (last (S, 3) - 6) < 1e-9,
             sv ? "hybrid ZOH + integrator (dopri45)" : "hybrid ZOH + integrator (rk4)",
             last (S, 3), 6);
    }

  /* 9. vectors: mux, matrix gain, demux, state space with 2 input ports */
  {
    Sim S; S.create (7);
    double a[] = { 1 }, b[] = { 2 };
    double K[] = { 2, 2, 1, 1, 1, -1 };
    double ss[] = { 1, 2, 1, -1, 1, 1, 1, 0, 0, 0 };
    int ports[] = { 2, 1, 1 }, dm[] = { 0, 0 };
    blk (S, 0, "const", "A", 0, 1, a, 1);
    blk (S, 1, "const", "B", 0, 1, b, 1);
    blk (S, 2, "mux", "Mux", 2, 1, 0, 0);
    blk (S, 3, "gain", "K", 1, 1, K, 6);
    blk (S, 4, "demux", "Demux", 1, 2, 0, 0, dm, 2);
    blk (S, 5, "ss", "SS", 2, 1, ss, 10, ports, 3);
    blk (S, 6, "toworkspace", "y", 1, 0, 0, 0);
    S.connect (0, 0, 2, 0); S.connect (1, 0, 2, 1); S.connect (2, 0, 3, 0);
    S.connect (3, 0, 4, 0); S.connect (4, 0, 5, 0); S.connect (4, 1, 5, 1);
    S.connect (5, 0, 6, 0);
    Options o; o.solver = SOLVER_RK4; o.tstop = 3; o.h = 1e-3;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    double want = 2 * (1 - exp (-3.0));      /* input sum = 3 + (-1) = 2 */
    check (! r && fabs (last (S, 6) - want) < 1e-9,
           "mux -> 2x2 gain -> demux -> 2-port state space", last (S, 6), want);
    check (S.blocks[3].out_w[0] == 2 && S.blocks[2].out_w[0] == 2,
           "vector widths propagated");
  }

  /* 10. width inference through a loop with a scalar initial condition */
  {
    Sim S; S.create (3);
    double ig[] = { -1e300, 1e300, 1 }, g[] = { 1, 1, -1 };
    blk (S, 0, "integrator", "I", 1, 1, ig, 3);
    blk (S, 1, "gain", "G", 1, 1, g, 3);
    blk (S, 2, "toworkspace", "y", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (1, 0, 0, 0); S.connect (0, 0, 2, 0);
    Options o; o.solver = SOLVER_DOPRI45; o.tstop = 2; o.rtol = 1e-9; o.atol = 1e-12;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    check (! r && fabs (last (S, 2) - exp (-2.0)) < 1e-7,
           "loop width defaults to 1: x' = -x", last (S, 2), exp (-2.0));
  }

  /* 11. discrete transfer function: y_k = 0.5 y_{k-1} + u_{k-1}, step */
  {
    Sim S; S.create (3);
    double st[] = { 0, 0, 1 };
    double dtf[] = { 1, 2, 1, 1, -0.5 };     /* 1/(z - 0.5) */
    blk (S, 0, "step", "U", 0, 1, st, 3);
    blk (S, 1, "dtf", "H", 1, 1, dtf, 5, 0, 0, 1.0);
    blk (S, 2, "toworkspace", "y", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (1, 0, 2, 0);
    Options o; o.solver = SOLVER_DISCRETE; o.tstop = 30;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    check (! r && fabs (last (S, 2) - 2) < 1e-6, "discrete TF 1/(z-0.5) -> 2",
           last (S, 2), 2);
    check (! r && fabs (at_time (S, 2, 2.0) - 1.5) < 1e-12,
           "discrete TF y(2) = 1.5", at_time (S, 2, 2.0), 1.5);
  }


  /* 13. example "pid": PID with limits and anti-windup, disturbance */
  {
    Sim S; S.create (8);
    double ref[] = { 1, 0, 1 }, dist[] = { 15, 0, -0.5 };
    int pm[] = { 1, -1 }, pp[] = { 1, 1 };
    double pid[] = { 3, 1.5, 2, 20, -4, 4, 1, 0 };
    double tf[] = { 1, 4, 1, 1, 3, 3, 1 };
    blk (S, 0, "step", "Reference", 0, 1, ref, 3);
    blk (S, 1, "sum", "Error", 2, 1, 0, 0, pm, 2);
    blk (S, 2, "pid", "PID", 1, 1, pid, 8);
    blk (S, 3, "sum", "PlantInput", 2, 1, 0, 0, pp, 2);
    blk (S, 4, "step", "Disturbance", 0, 1, dist, 3);
    blk (S, 5, "tf", "Plant", 1, 1, tf, 7);
    blk (S, 6, "toworkspace", "y", 1, 0, 0, 0);
    blk (S, 7, "toworkspace", "u", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (5, 0, 1, 1); S.connect (1, 0, 2, 0);
    S.connect (2, 0, 3, 0); S.connect (4, 0, 3, 1); S.connect (3, 0, 5, 0);
    S.connect (5, 0, 6, 0); S.connect (2, 0, 7, 0);
    Options o; o.solver = SOLVER_DOPRI45; o.tstop = 30;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    double ymax = 0, umax = 0;
    Recorder &ry = S.blocks[6].rec, &ru = S.blocks[7].rec;
    for (long i = 0; i < ry.n; i++) if (ry.y[i] > ymax) ymax = ry.y[i];
    for (long i = 0; i < ru.n; i++) if (fabs (ru.y[i]) > umax) umax = fabs (ru.y[i]);
    printf ("        pid example: y(14)=%.4f y(30)=%.4f max y=%.3f max|u|=%.3f steps=%ld\n",
            at_time (S, 6, 14), last (S, 6), ymax, umax, ry.n);
    check (! r && fabs (at_time (S, 6, 14) - 1) < 0.02 && fabs (last (S, 6) - 1) < 0.02
           && umax <= 4 + 1e-12, "example pid: tracks reference and rejects disturbance");
  }

  /* 14. example "observer": state feedback + Luenberger observer + noise */
  {
    Sim S; S.create (11);
    double ref[] = { 2, 0, 1 };
    double nbar[] = { 1, 1, 6 };
    int pp[] = { 1, 1 };
    /* plant: A=[0 1;-2 -0.5] B=[0;1] C=eye(2) D=0 x0=[1;0] */
    double plant[] = { 2, 1, 2,  0, 1, -2, -0.5,  0, 1,  1, 0, 0, 1,  0, 0,  1, 0 };
    double Cm[] = { 1, 2, 1, 0 };
    double noise[] = { 0, 0.01, 1 };
    /* observer: Ao = A - L C, Bo = [B L], L = [16.5; 61.75] */
    double obs[] = { 2, 2, 2,  -16.5, 1, -63.75, -0.5,  0, 16.5, 1, 61.75,
                     1, 0, 0, 1,  0, 0, 0, 0,  0, 0 };
    double K[] = { 1, 2, -4, -4.5 };
    int ports[] = { 2, 1, 1 };
    blk (S, 0, "step", "Reference", 0, 1, ref, 3);
    blk (S, 1, "gain", "Nbar", 1, 1, nbar, 3);
    blk (S, 2, "sum", "U", 2, 1, 0, 0, pp, 2);
    blk (S, 3, "ss", "Plant", 1, 1, plant, 17);
    blk (S, 4, "gain", "Measure", 1, 1, Cm, 4);
    blk (S, 5, "noise", "Noise", 0, 1, noise, 3, 0, 0, 0.01);
    blk (S, 6, "sum", "Ymeas", 2, 1, 0, 0, pp, 2);
    blk (S, 7, "ss", "Observer", 2, 1, obs, 21, ports, 3);
    blk (S, 8, "gain", "Feedback", 1, 1, K, 4);
    blk (S, 9, "mux", "Mux", 2, 1, 0, 0);
    blk (S, 10, "toworkspace", "x", 1, 0, 0, 0);
    S.connect (0, 0, 1, 0); S.connect (1, 0, 2, 0); S.connect (8, 0, 2, 1);
    S.connect (2, 0, 3, 0); S.connect (3, 0, 4, 0); S.connect (4, 0, 6, 0);
    S.connect (5, 0, 6, 1); S.connect (2, 0, 7, 0); S.connect (6, 0, 7, 1);
    S.connect (7, 0, 8, 0); S.connect (3, 0, 9, 0); S.connect (7, 0, 9, 1);
    S.connect (9, 0, 10, 0);
    Options o; o.solver = SOLVER_DOPRI45; o.tstop = 10;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    double e1 = fabs (last (S, 10, 0) - last (S, 10, 2));
    printf ("        observer example: x1(10)=%.4f xhat1(10)=%.4f |e|=%.2e samples=%ld\n",
            last (S, 10, 0), last (S, 10, 2), e1, S.blocks[10].rec.n);
    check (! r && fabs (last (S, 10, 0) - 1) < 0.02 && e1 < 0.02,
           "example observer: output reaches 1 and estimate converges");
  }

  /* 12. speed: 2nd order loop, 1e6 RK4 steps */
  {
    Sim S; S.create (5);
    double st[] = { 0, 0, 1 };
    int sg[] = { 1, -1 };
    double pid[] = { 2, 1, 0.5, 100, -1e300, 1e300, 0, 0 };
    double tf[] = { 1, 3, 1, 1, 2, 1 };
    int dec[] = { 100 };
    blk (S, 0, "step", "Ref", 0, 1, st, 3);
    blk (S, 1, "sum", "Err", 2, 1, 0, 0, sg, 2);
    blk (S, 2, "pid", "PID", 1, 1, pid, 8);
    blk (S, 3, "tf", "Plant", 1, 1, tf, 6);
    blk (S, 4, "toworkspace", "y", 1, 0, 0, 0, dec, 1);
    S.connect (0, 0, 1, 0); S.connect (3, 0, 1, 1); S.connect (1, 0, 2, 0);
    S.connect (2, 0, 3, 0); S.connect (3, 0, 4, 0);
    Options o; o.solver = SOLVER_RK4; o.tstop = 1000; o.h = 1e-3;
    clock_t c0 = clock ();
    int r = S.compile () || S.run (o);
    double secs = (double) (clock () - c0) / CLOCKS_PER_SEC;
    printf ("        1e6 RK4 steps of a PID loop: %.3f s (%ld samples kept)\n",
            secs, S.blocks[4].rec.n);
    check (! r && S.blocks[4].rec.n == 10001, "decimation keeps 1 of 100");
  }

  /* discontinuous sources at the end of a solver step: the stages of the
     step that ends at the edge must use the left limit, so the integral
     of a step or a pulse is exact for every solver                      */
  {
    const int sv[] = { SOLVER_EULER, SOLVER_HEUN, SOLVER_RK4, SOLVER_RK23,
                       SOLVER_DOPRI45 };
    const char *nm[] = { "euler", "heun", "rk4", "rk23", "dopri45" };
    for (int k = 0; k < 5; k++)
      {
        Sim S; S.create (4);
        double st[] = { 1, 0, 1 };             /* step at t = 1       */
        blk (S, 0, "step", "Step", 0, 1, st, 3);
        double pu[] = { 1, 1, 50, 0 };         /* 1 s period, 50 %    */
        blk (S, 1, "pulse", "Pulse", 0, 1, pu, 4);
        double ig[] = { -1e300, 1e300, 0 };
        blk (S, 2, "integrator", "I1", 1, 1, ig, 3);
        blk (S, 3, "integrator", "I2", 1, 1, ig, 3);
        S.connect (0, 0, 2, 0); S.connect (1, 0, 3, 0);
        Options o; o.solver = sv[k]; o.tstop = 3; o.h = 0.1;
        o.rtol = 1e-6; o.atol = 1e-8; o.hmax = 0.1;
        int r = S.compile () || S.run (o);
        if (r) printf ("%s\n", S.err);
        double x1 = S.blocks[2].x[0], x2 = S.blocks[3].x[0];
        char msg[128];
        snprintf (msg, sizeof msg, "%s: integral of step and pulse at edges", nm[k]);
        check (! r && fabs (x1 - 2) < 1e-12 && fabs (x2 - 1.5) < 1e-12, msg,
               fabs (x1 - 2) > fabs (x2 - 1.5) ? x1 : x2,
               fabs (x1 - 2) > fabs (x2 - 1.5) ? 2 : 1.5);
      }
  }

  /* To Plot with several inputs records them side by side */
  {
    Sim S; S.create (3);
    double c1[] = { 1 }, c2[] = { 2, 3 };
    blk (S, 0, "const", "A", 0, 1, c1, 1);
    blk (S, 1, "const", "B", 0, 1, c2, 2);
    blk (S, 2, "toplot", "P", 2, 0, 0, 0);
    S.connect (0, 0, 2, 0); S.connect (1, 0, 2, 1);
    Options o; o.solver = SOLVER_DISCRETE; o.tstop = 1; o.h = 0.5;
    int r = S.compile () || S.run (o);
    if (r) printf ("%s\n", S.err);
    Recorder &R = S.blocks[2].rec;
    check (! r && R.w == 3 && R.n >= 2 && R.y[0] == 1 && R.y[1] == 2
           && R.y[2] == 3, "To Plot with two inputs (widths 1 and 2)");
  }

  printf ("\n%d passed, %d failed\n", npass, nfail);
  return nfail ? 1 : 0;
}
