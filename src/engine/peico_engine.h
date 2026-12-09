/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * peico_engine.h : core simulation engine.
 *
 * The engine is plain C++ and depends ONLY on the C standard library
 * (math, string, stdio, stdlib, stdarg).  It knows nothing about Octave:
 * the Octave gateway (__peico_sim__.cc) fills a Sim object, runs it and
 * copies the recorded data back.  This keeps the engine testable on its
 * own and reusable from any other front end.
 *
 * Main concepts
 *  - Block   : an instance of a Kernel with its own parameters, ports,
 *              continuous states (x), discrete states (xd) and work memory.
 *  - Kernel  : the code of a block type (a table of function pointers).
 *  - Signals : every output port owns a contiguous slice of one global
 *              buffer; an input port is just a pointer to the slice of the
 *              output that feeds it (zero copies while simulating).
 *  - Graph   : directed graph output -> input.  Only edges that enter a
 *              block with direct feedthrough create ordering constraints;
 *              a cycle made only of such edges is an algebraic loop.
 */
#ifndef PEICO_ENGINE_H
#define PEICO_ENGINE_H

namespace peico
{
  struct Sim;
  struct Block;

  /* ---- kernel interface -------------------------------------------- */

  /* Called before input widths are known.  May set out_w[k] (>0) when the
     width follows from the parameters alone (sources, Integrator with a
     vector initial condition, state space, ...).                       */
  typedef void   (*PrewFn)   (Block *b);
  /* Called once every input width is known.  Must set all out_w[k], nx,
     nd, nw and feedthrough, and validate dimensions.  Return 0 if OK,
     otherwise write a message with sim_fail() and return -1.           */
  typedef int    (*SetupFn)  (Block *b);
  /* Initial values of x, xd and w (memory is already zeroed).           */
  typedef void   (*InitFn)   (Block *b);
  /* y = g(t, x, xd, u).  Discrete blocks are only called on sample hits;
     between hits their outputs are held.  b->sim->major is 1 at a major
     time step and 0 inside a solver step (Runge-Kutta stages).  A block
     with a time discontinuity must return its left limit in a minor step
     taken exactly at the discontinuity: the solver is then integrating
     the interval that ends there.                                      */
  typedef void   (*OutputFn) (Block *b, double t);
  /* dx = f(t, x, u)                                                    */
  typedef void   (*DerivFn)  (Block *b, double t);
  /* xd = h(t, xd, u), only on sample hits, after all outputs.          */
  typedef void   (*UpdateFn) (Block *b, double t);
  /* Next discontinuity strictly after t (or a huge value).             */
  typedef double (*BreakFn)  (Block *b, double t);

  enum KernelFlags
  {
    KF_NONE      = 0,
    KF_DEFAULT_W1 = 1,   /* width may default to 1 if it cannot be inferred */
    KF_RECORD    = 2,    /* sink that records its input                     */
    KF_EXTERNAL  = 4     /* calls back into the host (Octave function)      */
  };

  struct Kernel
  {
    const char *name;
    PrewFn   prew;
    SetupFn  setup;
    InitFn   init;
    OutputFn output;
    DerivFn  deriv;
    UpdateFn update;
    BreakFn  nextbreak;
    int      flags;
  };

  /* Registry: returns null if the name is unknown (peico_registry.cc). */
  const Kernel *find_kernel (const char *name);
  int  kernel_count ();
  const Kernel *kernel_at (int i);

  /* ---- recorded data of a sink ------------------------------------- */
  struct Recorder
  {
    double *t;      /* time samples                  */
    double *y;      /* n x w, row major              */
    long    n, cap;
    int     w;
    int     decim;  /* keep 1 of every decim samples */
    long    count;
  };

  /* ---- block instance ---------------------------------------------- */
  struct Block
  {
    Sim          *sim;
    const Kernel *k;
    int           index;
    char         *name;

    int nin, nout;
    int *in_w, *out_w;           /* port widths                         */
    int *src_blk, *src_port;     /* who feeds each input (-1: nobody)   */
    const double **u;            /* input data  (points into signals)   */
    double       **y;            /* output data (points into signals)   */

    double *rp;  int nrp;        /* real parameters                     */
    int    *ip;  int nip;        /* integer parameters                  */

    double Ts;                   /* sample time; >0 => discrete block   */
    double Toff;                 /* sample offset                       */

    int     nx;  double *x, *dx; long xoff;   /* continuous states       */
    int     nd;  double *xd;                  /* discrete states         */
    int     nw;  double *w;                   /* persistent work memory  */

    int feedthrough;             /* output depends directly on input    */
    int hit;                     /* 1 when a sample hit is being served */
    int ready;                   /* setup done                          */

    Recorder rec;
  };

  /* ---- host callbacks ---------------------------------------------- */
  /* Evaluate a user function block: y = f(t,u).  Return 0 if OK.       */
  typedef int  (*ExtFn)  (void *ctx, int blk, double t,
                          const double *u, int nu, double *y, int ny);
  /* Periodic call so the host can process Ctrl-C (may throw).          */
  typedef void (*PollFn) (void *ctx);

  enum Solver
  {
    SOLVER_EULER = 0,   /* fixed step, order 1 */
    SOLVER_HEUN,        /* fixed step, order 2 */
    SOLVER_RK4,         /* fixed step, order 4 */
    SOLVER_RK23,        /* variable step, Bogacki-Shampine 3(2) */
    SOLVER_DOPRI45,     /* variable step, Dormand-Prince 5(4)   */
    SOLVER_DISCRETE     /* no continuous states: jump hit to hit */
  };

  int solver_from_name (const char *s);   /* -1 if unknown */

  struct Options
  {
    int    solver;
    double t0, tstop;
    double h;        /* fixed step / initial step for variable step    */
    double rtol, atol;
    double hmax, hmin;
    long   maxsteps;
    Options ();
  };

  /* ---- the simulation ---------------------------------------------- */
  struct Sim
  {
    Sim ();
    ~Sim ();

    /* building (indices are 0-based) */
    int  create (int nblocks);
    int  set_block (int i, const char *kernel, const char *name,
                    int nin, int nout,
                    const double *rp, int nrp, const int *ip, int nip,
                    double Ts);
    int  connect (int sb, int sp, int db, int dp);

    /* analysis: widths, setup, algebraic loops, order, memory */
    int  compile ();
    /* run after compile() */
    int  run (const Options &o);

    void *alloc (long bytes);     /* zeroed, freed by ~Sim            */

    int    nb;
    Block *blocks;
    int   *order;                 /* execution order                  */
    long   nsig;  double *sig;    /* all output signals               */
    long   nx;                    /* total continuous states          */
    double *X, *DX;               /* state seen by blocks / derivative*/
    int    has_discrete;
    double tnow;
    int    major;                 /* 1: major time step, 0: solver stage */
    int    failed;
    char   err[1024];

    ExtFn  ext;   void *extctx;
    PollFn poll;  void *pollctx;

    /* private */
    void **mem; long nmem, capmem;
    int  infer_widths ();
    int  sort_blocks ();
    void outputs (double t, int major);
    void derivs  (double t);
    void updates (double t);
    void record  (double t);
    int  mark_hits (double t);
    double next_hit (double t);
    double next_break (double t);
    int  run_fixed (const Options &o);
    int  run_variable (const Options &o);
    int  run_discrete (const Options &o);
  };

  /* write an error message (printf style) and mark the simulation failed */
  int sim_fail (Sim *s, const char *fmt, ...);
  int blk_fail (Block *b, const char *fmt, ...);
}

#endif
