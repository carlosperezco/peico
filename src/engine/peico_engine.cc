/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * peico_engine.cc : graph analysis and time integration.
 */
#include <cmath>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#include "peico_engine.h"

namespace peico
{
  static const double BIG = 1e300;

  /* ================================================================== */
  /* errors                                                             */
  /* ================================================================== */

  int sim_fail (Sim *s, const char *fmt, ...)
  {
    if (s->failed)          /* keep the first (root cause) message */
      return -1;
    va_list ap;
    va_start (ap, fmt);
    vsnprintf (s->err, sizeof (s->err), fmt, ap);
    va_end (ap);
    s->failed = 1;
    return -1;
  }

  int blk_fail (Block *b, const char *fmt, ...)
  {
    Sim *s = b->sim;
    if (s->failed)
      return -1;
    char msg[800];
    va_list ap;
    va_start (ap, fmt);
    vsnprintf (msg, sizeof (msg), fmt, ap);
    va_end (ap);
    snprintf (s->err, sizeof (s->err), "Block '%s': %s", b->name, msg);
    s->failed = 1;
    return -1;
  }

  /* ================================================================== */
  /* options                                                            */
  /* ================================================================== */

  Options::Options ()
    : solver (SOLVER_DOPRI45), t0 (0), tstop (10), h (0), rtol (1e-4),
      atol (1e-6), hmax (0), hmin (0), maxsteps (50000000L)
  { }

  int solver_from_name (const char *s)
  {
    if (! strcmp (s, "euler") || ! strcmp (s, "ode1")) return SOLVER_EULER;
    if (! strcmp (s, "heun")  || ! strcmp (s, "ode2")) return SOLVER_HEUN;
    if (! strcmp (s, "rk4")   || ! strcmp (s, "ode4")) return SOLVER_RK4;
    if (! strcmp (s, "rk23")  || ! strcmp (s, "ode23")) return SOLVER_RK23;
    if (! strcmp (s, "rk45")  || ! strcmp (s, "ode45")
        || ! strcmp (s, "dopri45")) return SOLVER_DOPRI45;
    if (! strcmp (s, "discrete")) return SOLVER_DISCRETE;
    return -1;
  }

  /* ================================================================== */
  /* memory: every allocation is owned by the Sim and freed at the end  */
  /* ================================================================== */

  Sim::Sim ()
    : nb (0), blocks (0), order (0), nsig (0), sig (0), nx (0), X (0),
      DX (0), has_discrete (0), tnow (0), major (1), failed (0), ext (0), extctx (0),
      poll (0), pollctx (0), mem (0), nmem (0), capmem (0)
  {
    err[0] = 0;
  }

  Sim::~Sim ()
  {
    /* recorders grow with realloc, outside the arena */
    for (int i = 0; i < nb && blocks; i++)
      {
        free (blocks[i].rec.t);
        free (blocks[i].rec.y);
      }
    for (long i = 0; i < nmem; i++)
      free (mem[i]);
    free (mem);
  }

  void *Sim::alloc (long bytes)
  {
    if (bytes <= 0)
      bytes = 1;
    void *p = calloc (1, (size_t) bytes);
    if (! p)
      return 0;
    if (nmem == capmem)
      {
        long nc = capmem ? 2 * capmem : 64;
        void **nm = (void **) realloc (mem, nc * sizeof (void *));
        if (! nm)
          {
            free (p);
            return 0;
          }
        mem = nm;
        capmem = nc;
      }
    mem[nmem++] = p;
    return p;
  }

  /* ================================================================== */
  /* building                                                           */
  /* ================================================================== */

  int Sim::create (int n)
  {
    nb = n;
    blocks = (Block *) alloc ((long) n * sizeof (Block));
    if (! blocks)
      return sim_fail (this, "Out of memory");
    for (int i = 0; i < n; i++)
      {
        blocks[i].sim = this;
        blocks[i].index = i;
      }
    return 0;
  }

  int Sim::set_block (int i, const char *kernel, const char *name,
                      int nin, int nout, const double *rp, int nrp,
                      const int *ip, int nip, double Ts)
  {
    if (i < 0 || i >= nb)
      return sim_fail (this, "Internal error: block index %d", i);
    Block *b = &blocks[i];

    size_t ln = strlen (name);
    b->name = (char *) alloc ((long) ln + 1);
    if (! b->name)
      return sim_fail (this, "Out of memory");
    memcpy (b->name, name, ln + 1);

    b->k = find_kernel (kernel);
    if (! b->k)
      return sim_fail (this, "Block '%s': unknown kernel '%s'. Was the "
                       "package compiled with this block?", name, kernel);
    if (nin < 0 || nout < 0)
      return sim_fail (this, "Block '%s': invalid number of ports", name);

    b->nin = nin;
    b->nout = nout;
    b->in_w     = (int *) alloc ((nin + 1) * sizeof (int));
    b->src_blk  = (int *) alloc ((nin + 1) * sizeof (int));
    b->src_port = (int *) alloc ((nin + 1) * sizeof (int));
    b->u        = (const double **) alloc ((nin + 1) * sizeof (double *));
    b->out_w    = (int *) alloc ((nout + 1) * sizeof (int));
    b->y        = (double **) alloc ((nout + 1) * sizeof (double *));
    b->rp       = (double *) alloc ((nrp + 1) * sizeof (double));
    b->ip       = (int *) alloc ((nip + 1) * sizeof (int));
    if (! b->in_w || ! b->src_blk || ! b->src_port || ! b->u || ! b->out_w
        || ! b->y || ! b->rp || ! b->ip)
      return sim_fail (this, "Out of memory");
    for (int k = 0; k < nin; k++)
      b->src_blk[k] = b->src_port[k] = -1;
    if (nrp)
      memcpy (b->rp, rp, nrp * sizeof (double));
    if (nip)
      memcpy (b->ip, ip, nip * sizeof (int));
    b->nrp = nrp;
    b->nip = nip;
    b->Ts = Ts > 0 ? Ts : 0;
    b->Toff = 0;
    return 0;
  }

  int Sim::connect (int sb, int sp, int db, int dp)
  {
    if (sb < 0 || sb >= nb || db < 0 || db >= nb)
      return sim_fail (this, "Connection refers to a non existing block");
    Block *s = &blocks[sb], *d = &blocks[db];
    if (sp < 0 || sp >= s->nout)
      return sim_fail (this, "Block '%s' has no output port %d",
                       s->name, sp + 1);
    if (dp < 0 || dp >= d->nin)
      return sim_fail (this, "Block '%s' has no input port %d",
                       d->name, dp + 1);
    if (d->src_blk[dp] >= 0)
      return sim_fail (this, "Input port %d of block '%s' has more than "
                       "one connection", dp + 1, d->name);
    d->src_blk[dp] = sb;
    d->src_port[dp] = sp;
    return 0;
  }

  /* ================================================================== */
  /* signal widths                                                      */
  /* ================================================================== */

  int Sim::infer_widths ()
  {
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        for (int k = 0; k < b->nout; k++)
          b->out_w[k] = 0;
        if (b->k->prew)
          b->k->prew (b);
      }

    int *pre = (int *) alloc (sizeof (int) * 64);
    int precap = 64;

    for (;;)
      {
        int pending = 0, progress = 0;
        for (int i = 0; i < nb; i++)
          {
            Block *b = &blocks[i];
            if (b->ready)
              continue;
            int known = 1;
            for (int k = 0; k < b->nin; k++)
              if (blocks[b->src_blk[k]].out_w[b->src_port[k]] <= 0)
                {
                  known = 0;
                  break;
                }
            if (! known)
              {
                pending++;
                continue;
              }
            for (int k = 0; k < b->nin; k++)
              b->in_w[k] = blocks[b->src_blk[k]].out_w[b->src_port[k]];

            if (b->nout > precap)
              {
                precap = b->nout;
                pre = (int *) alloc (sizeof (int) * precap);
              }
            for (int k = 0; k < b->nout; k++)
              pre[k] = b->out_w[k];

            if (b->k->setup && b->k->setup (b) < 0)
              return -1;

            for (int k = 0; k < b->nout; k++)
              {
                if (b->out_w[k] <= 0)
                  return sim_fail (this, "Block '%s': could not determine "
                                   "the width of output %d", b->name, k + 1);
                if (pre[k] > 0 && pre[k] != b->out_w[k])
                  return sim_fail (this, "Dimension mismatch at block '%s', "
                                   "output %d: width %d was assumed in a "
                                   "feedback loop but the block produces %d. "
                                   "Give its initial condition the right "
                                   "length.", b->name, k + 1, pre[k],
                                   b->out_w[k]);
              }
            b->ready = 1;
            progress = 1;
          }
        if (! pending)
          break;
        if (progress)
          continue;

        /* stalled: a feedback loop whose width is not fixed by any
           parameter.  Assume width 1 at one block (preferably a dynamic
           one) and retry; setup() later rejects any inconsistency.     */
        int fixed = 0;
        for (int pass = 0; pass < 2 && ! fixed; pass++)
          for (int i = 0; i < nb && ! fixed; i++)
            {
              Block *b = &blocks[i];
              if (b->ready || b->nout == 0)
                continue;
              if (pass == 0 && ! (b->k->flags & KF_DEFAULT_W1))
                continue;
              for (int k = 0; k < b->nout; k++)
                if (b->out_w[k] <= 0)
                  {
                    b->out_w[k] = 1;
                    fixed = 1;
                  }
            }
        if (! fixed)
          {
            char list[600];
            list[0] = 0;
            for (int i = 0; i < nb; i++)
              if (! blocks[i].ready
                  && strlen (list) + strlen (blocks[i].name) + 4 < sizeof (list))
                {
                  if (list[0])
                    strcat (list, ", ");
                  strcat (list, blocks[i].name);
                }
            return sim_fail (this, "Cannot determine signal widths in a "
                             "feedback loop. Blocks involved: %s", list);
          }
      }
    return 0;
  }

  /* ================================================================== */
  /* execution order and algebraic loops                                */
  /* ================================================================== */

  int Sim::sort_blocks ()
  {
    int *indeg = (int *) alloc (sizeof (int) * (nb + 1));
    int *nedge = (int *) alloc (sizeof (int) * (nb + 1));
    int *first = (int *) alloc (sizeof (int) * (nb + 2));
    int  ne = 0;
    for (int i = 0; i < nb; i++)
      if (blocks[i].feedthrough)
        for (int k = 0; k < blocks[i].nin; k++)
          {
            nedge[blocks[i].src_blk[k]]++;
            indeg[i]++;
            ne++;
          }
    /* compressed adjacency list: edges src -> feedthrough dst */
    int *adj = (int *) alloc (sizeof (int) * (ne + 1));
    int *fill = (int *) alloc (sizeof (int) * (nb + 1));
    first[0] = 0;
    for (int i = 0; i < nb; i++)
      first[i + 1] = first[i] + nedge[i];
    for (int i = 0; i < nb; i++)
      if (blocks[i].feedthrough)
        for (int k = 0; k < blocks[i].nin; k++)
          {
            int s = blocks[i].src_blk[k];
            adj[first[s] + fill[s]++] = i;
          }

    order = (int *) alloc (sizeof (int) * (nb + 1));
    int head = 0, tail = 0;
    for (int i = 0; i < nb; i++)
      if (indeg[i] == 0)
        order[tail++] = i;
    while (head < tail)
      {
        int v = order[head++];
        for (int e = first[v]; e < first[v + 1]; e++)
          if (--indeg[adj[e]] == 0)
            order[tail++] = adj[e];
      }
    if (tail == nb)
      return 0;

    /* Algebraic loop.  Walk backwards along feedthrough edges inside the
       unsorted set until a block repeats: that closes a cycle.          */
    int *seen = (int *) alloc (sizeof (int) * (nb + 1));
    int *path = (int *) alloc (sizeof (int) * (nb + 1));
    int v = -1;
    for (int i = 0; i < nb; i++)
      if (indeg[i] > 0)
        {
          v = i;
          break;
        }
    int len = 0;
    while (v >= 0 && ! seen[v])
      {
        seen[v] = len + 1;
        path[len++] = v;
        int nxt = -1;
        for (int k = 0; k < blocks[v].nin; k++)
          {
            int s = blocks[v].src_blk[k];
            if (indeg[s] > 0 && blocks[s].feedthrough)
              {
                nxt = s;
                break;
              }
          }
        v = nxt;
      }
    char msg[700];
    msg[0] = 0;
    if (v >= 0)
      {
        int start = seen[v] - 1;
        /* path goes against the signal flow: print it reversed */
        for (int j = len - 1; j >= start; j--)
          {
            if (strlen (msg) + strlen (blocks[path[j]].name) + 8 > sizeof (msg))
              break;
            strcat (msg, blocks[path[j]].name);
            strcat (msg, " -> ");
          }
        if (strlen (msg) + strlen (blocks[path[len - 1]].name) < sizeof (msg))
          strcat (msg, blocks[path[len - 1]].name);
      }
    return sim_fail (this, "Algebraic loop detected: %s. Every feedback "
                     "loop needs at least one block without direct "
                     "feedthrough (Integrator, Unit Delay, strictly proper "
                     "transfer function, ...).", msg);
  }

  /* ================================================================== */
  /* compile                                                            */
  /* ================================================================== */

  int Sim::compile ()
  {
    if (failed)
      return -1;
    for (int i = 0; i < nb; i++)
      if (! blocks[i].k)
        return sim_fail (this, "Internal error: block %d was not defined", i);
    for (int i = 0; i < nb; i++)
      for (int k = 0; k < blocks[i].nin; k++)
        if (blocks[i].src_blk[k] < 0)
          return sim_fail (this, "Input port %d of block '%s' is not "
                           "connected", k + 1, blocks[i].name);

    if (infer_widths () < 0)
      return -1;

    /* states and work memory */
    nx = 0;
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        if (b->nx < 0 || b->nd < 0 || b->nw < 0)
          return sim_fail (this, "Block '%s': negative state size", b->name);
        b->xoff = nx;
        nx += b->nx;
        b->xd = (double *) alloc (sizeof (double) * (b->nd + 1));
        b->w  = (double *) alloc (sizeof (double) * (b->nw + 1));
        if (! b->xd || ! b->w)
          return sim_fail (this, "Out of memory");
        if (b->Ts > 0)
          has_discrete = 1;
      }
    X  = (double *) alloc (sizeof (double) * (nx + 1));
    DX = (double *) alloc (sizeof (double) * (nx + 1));
    if (! X || ! DX)
      return sim_fail (this, "Out of memory");
    for (int i = 0; i < nb; i++)
      {
        blocks[i].x  = X  + blocks[i].xoff;
        blocks[i].dx = DX + blocks[i].xoff;
      }

    /* one contiguous buffer for all signals */
    nsig = 0;
    for (int i = 0; i < nb; i++)
      for (int k = 0; k < blocks[i].nout; k++)
        nsig += blocks[i].out_w[k];
    sig = (double *) alloc (sizeof (double) * (nsig + 1));
    if (! sig)
      return sim_fail (this, "Out of memory");
    long off = 0;
    for (int i = 0; i < nb; i++)
      for (int k = 0; k < blocks[i].nout; k++)
        {
          blocks[i].y[k] = sig + off;
          off += blocks[i].out_w[k];
        }
    for (int i = 0; i < nb; i++)
      for (int k = 0; k < blocks[i].nin; k++)
        blocks[i].u[k] = blocks[blocks[i].src_blk[k]].y[blocks[i].src_port[k]];

    if (sort_blocks () < 0)
      return -1;

    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        if (b->k->flags & KF_RECORD)
          {
            b->rec.w = 0;
            for (int k = 0; k < b->nin; k++)
              b->rec.w += b->in_w[k];
            b->rec.decim = (b->nip > 0 && b->ip[0] > 1) ? b->ip[0] : 1;
          }
        if (b->k->init)
          b->k->init (b);
      }
    return failed ? -1 : 0;
  }

  /* ================================================================== */
  /* evaluation                                                         */
  /* ================================================================== */

  int Sim::mark_hits (double t)
  {
    int n = 0;
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        b->hit = 0;
        if (b->Ts <= 0)
          continue;
        double q = (t - b->Toff) / b->Ts;
        double k = floor (q + 0.5);
        double tol = 1e-9 * (fabs (t) > 1 ? fabs (t) : 1);
        if (k >= 0 && fabs (t - b->Toff - k * b->Ts) <= tol)
          {
            b->hit = 1;
            n++;
          }
      }
    return n;
  }

  double Sim::next_hit (double t)
  {
    double best = BIG;
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        if (b->Ts <= 0)
          continue;
        double q = (t - b->Toff) / b->Ts;
        double n = floor (q + 1e-9) + 1;
        if (n < 0)
          n = 0;
        double th = b->Toff + n * b->Ts;
        if (th < best)
          best = th;
      }
    return best;
  }

  double Sim::next_break (double t)
  {
    double best = BIG;
    for (int i = 0; i < nb; i++)
      if (blocks[i].k->nextbreak)
        {
          double tb = blocks[i].k->nextbreak (&blocks[i], t);
          if (tb > t && tb < best)
            best = tb;
        }
    return best;
  }

  void Sim::outputs (double t, int major)
  {
    this->major = major;
    tnow = t;
    for (int j = 0; j < nb; j++)
      {
        Block *b = &blocks[order[j]];
        if (! b->k->output)
          continue;
        if (b->Ts > 0 && ! b->hit)
          continue;               /* discrete output is held */
        b->k->output (b, t);
      }
  }

  void Sim::derivs (double t)
  {
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        if (b->nx > 0 && b->k->deriv)
          b->k->deriv (b, t);
      }
  }

  void Sim::updates (double t)
  {
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        if (b->hit && b->k->update)
          b->k->update (b, t);
        b->hit = 0;
      }
  }

  static int rec_push (Block *b, double t)
  {
    Recorder *r = &b->rec;
    if (r->count++ % r->decim)
      return 0;
    if (r->n == r->cap)
      {
        long nc = r->cap ? 2 * r->cap : 1024;
        double *nt = (double *) realloc (r->t, sizeof (double) * nc);
        if (! nt)
          return -1;
        r->t = nt;
        double *ny = (double *) realloc (r->y, sizeof (double) * nc
                                         * (r->w > 0 ? r->w : 1));
        if (! ny)
          return -1;
        r->y = ny;
        r->cap = nc;
      }
    r->t[r->n] = t;
    double *dst = r->y + r->n * r->w;
    for (int k = 0; k < b->nin; k++)
      {
        memcpy (dst, b->u[k], sizeof (double) * b->in_w[k]);
        dst += b->in_w[k];
      }
    r->n++;
    return 0;
  }

  void Sim::record (double t)
  {
    for (int i = 0; i < nb; i++)
      {
        Block *b = &blocks[i];
        if (! (b->k->flags & KF_RECORD))
          continue;
        if (b->Ts > 0 && ! b->hit)
          continue;
        if (rec_push (b, t) < 0)
          {
            sim_fail (this, "Out of memory while recording '%s'", b->name);
            return;
          }
      }
  }

  /* ================================================================== */
  /* run                                                                */
  /* ================================================================== */

  int Sim::run (const Options &o)
  {
    if (failed)
      return -1;
    if (! (o.tstop > o.t0))
      return sim_fail (this, "Stop time must be greater than start time");

    int s = o.solver;
    if (nx == 0 && (s == SOLVER_RK23 || s == SOLVER_DOPRI45))
      s = SOLVER_DISCRETE;
    if (s == SOLVER_DISCRETE && nx > 0)
      return sim_fail (this, "The 'discrete' solver cannot be used: the "
                       "model has %ld continuous states", nx);

    Options oo = o;
    oo.solver = s;
    if (s == SOLVER_RK23 || s == SOLVER_DOPRI45)
      return run_variable (oo);
    if (s == SOLVER_DISCRETE)
      return run_discrete (oo);
    return run_fixed (oo);
  }

  /* f(t, Xs) -> D ; blocks always read X, so stage states are copied in */
  static inline void eval_f (Sim *S, double t, const double *Xs, double *D)
  {
    if (Xs != S->X)
      memcpy (S->X, Xs, sizeof (double) * S->nx);
    S->outputs (t, 0);
    S->derivs (t);
    memcpy (D, S->DX, sizeof (double) * S->nx);
  }

  int Sim::run_fixed (const Options &o)
  {
    double h = o.h;
    if (! (h > 0))
      h = (o.tstop - o.t0) / 1000.0;

    /* discrete rates must be integer multiples of the fixed step */
    for (int i = 0; i < nb; i++)
      if (blocks[i].Ts > 0)
        {
          double r = blocks[i].Ts / h;
          if (fabs (r - floor (r + 0.5)) > 1e-6 || r < 0.5)
            return sim_fail (this, "Block '%s': sample time %g is not an "
                             "integer multiple of the fixed step %g",
                             blocks[i].name, blocks[i].Ts, h);
        }

    long n = nx;
    double *Xn = (double *) alloc (sizeof (double) * (n + 1));
    double *Xt = (double *) alloc (sizeof (double) * (n + 1));
    double *K1 = (double *) alloc (sizeof (double) * (n + 1));
    double *K2 = (double *) alloc (sizeof (double) * (n + 1));
    double *K3 = (double *) alloc (sizeof (double) * (n + 1));
    double *K4 = (double *) alloc (sizeof (double) * (n + 1));
    if (! Xn || ! Xt || ! K1 || ! K2 || ! K3 || ! K4)
      return sim_fail (this, "Out of memory");

    double span = o.tstop - o.t0;
    long N = (long) ceil (span / h - 1e-9);
    if (N > o.maxsteps)
      return sim_fail (this, "Too many steps (%ld). Increase the step size "
                       "or the step limit.", N);

    for (long i = 0; i <= N; i++)
      {
        double t = (i == N) ? o.tstop : o.t0 + i * h;
        mark_hits (t);
        outputs (t, 1);
        if (failed) return -1;
        record (t);
        if (failed) return -1;
        updates (t);
        if (failed) return -1;
        if (i == N)
          break;
        if (poll && (i & 1023) == 0)
          poll (pollctx);
        if (n == 0)
          continue;

        double t1 = (i + 1 == N) ? o.tstop : o.t0 + (i + 1) * h;
        double hh = t1 - t;
        memcpy (Xn, X, sizeof (double) * n);
        /* k1 at (t, X): outputs are already consistent */
        derivs (t);
        memcpy (K1, DX, sizeof (double) * n);

        if (o.solver == SOLVER_EULER)
          {
            for (long j = 0; j < n; j++)
              X[j] = Xn[j] + hh * K1[j];
          }
        else if (o.solver == SOLVER_HEUN)
          {
            for (long j = 0; j < n; j++)
              Xt[j] = Xn[j] + hh * K1[j];
            eval_f (this, t1, Xt, K2);
            for (long j = 0; j < n; j++)
              X[j] = Xn[j] + 0.5 * hh * (K1[j] + K2[j]);
          }
        else
          {
            for (long j = 0; j < n; j++)
              Xt[j] = Xn[j] + 0.5 * hh * K1[j];
            eval_f (this, t + 0.5 * hh, Xt, K2);
            for (long j = 0; j < n; j++)
              Xt[j] = Xn[j] + 0.5 * hh * K2[j];
            eval_f (this, t + 0.5 * hh, Xt, K3);
            for (long j = 0; j < n; j++)
              Xt[j] = Xn[j] + hh * K3[j];
            eval_f (this, t1, Xt, K4);
            for (long j = 0; j < n; j++)
              X[j] = Xn[j] + hh / 6.0 * (K1[j] + 2 * K2[j] + 2 * K3[j] + K4[j]);
          }
        if (failed) return -1;
      }
    return 0;
  }

  int Sim::run_discrete (const Options &o)
  {
    double hgrid = o.hmax > 0 ? o.hmax : (o.h > 0 ? o.h : 0);
    if (! has_discrete && ! (hgrid > 0))
      hgrid = (o.tstop - o.t0) / 1000.0;
    double t = o.t0;
    long steps = 0;
    for (;;)
      {
        mark_hits (t);
        outputs (t, 1);
        if (failed) return -1;
        record (t);
        if (failed) return -1;
        updates (t);
        if (failed) return -1;
        if (t >= o.tstop)
          break;
        double tn = next_hit (t);
        if (hgrid > 0 && t + hgrid < tn)
          tn = t + hgrid;
        double tb = next_break (t);
        if (tb < tn)
          tn = tb;
        if (tn > o.tstop || o.tstop - tn < 1e-12 * (fabs (o.tstop) + 1))
          tn = o.tstop;
        t = tn;
        if (++steps > o.maxsteps)
          return sim_fail (this, "Too many steps (%ld)", steps);
        if (poll && (steps & 1023) == 0)
          poll (pollctx);
      }
    return 0;
  }

  /* ---- embedded Runge-Kutta pairs ---------------------------------- */
  struct Tableau
  {
    int s;               /* stages                                   */
    int q;               /* order of the error estimator             */
    double c[7];
    double a[7][7];
    double b[7];         /* solution weights (higher order)          */
    double e[7];         /* b - bhat : error weights                 */
  };

  static const Tableau DOPRI =
  {
    7, 4,
    { 0, 1.0/5, 3.0/10, 4.0/5, 8.0/9, 1, 1 },
    {
      { 0 },
      { 1.0/5 },
      { 3.0/40, 9.0/40 },
      { 44.0/45, -56.0/15, 32.0/9 },
      { 19372.0/6561, -25360.0/2187, 64448.0/6561, -212.0/729 },
      { 9017.0/3168, -355.0/33, 46732.0/5247, 49.0/176, -5103.0/18656 },
      { 35.0/384, 0, 500.0/1113, 125.0/192, -2187.0/6784, 11.0/84 }
    },
    { 35.0/384, 0, 500.0/1113, 125.0/192, -2187.0/6784, 11.0/84, 0 },
    { 35.0/384 - 5179.0/57600, 0, 500.0/1113 - 7571.0/16695,
      125.0/192 - 393.0/640, -2187.0/6784 + 92097.0/339200,
      11.0/84 - 187.0/2100, -1.0/40 }
  };

  static const Tableau BS23 =
  {
    4, 2,
    { 0, 1.0/2, 3.0/4, 1, 0, 0, 0 },
    {
      { 0 },
      { 1.0/2 },
      { 0, 3.0/4 },
      { 2.0/9, 1.0/3, 4.0/9 },
      { 0 }, { 0 }, { 0 }
    },
    { 2.0/9, 1.0/3, 4.0/9, 0, 0, 0, 0 },
    { 2.0/9 - 7.0/24, 1.0/3 - 1.0/4, 4.0/9 - 1.0/3, -1.0/8, 0, 0, 0 }
  };

  int Sim::run_variable (const Options &o)
  {
    const Tableau &T = (o.solver == SOLVER_RK23) ? BS23 : DOPRI;
    long n = nx;
    double *Xn = (double *) alloc (sizeof (double) * (n + 1));
    double *Xt = (double *) alloc (sizeof (double) * (n + 1));
    double *K[7];
    for (int i = 0; i < T.s; i++)
      {
        K[i] = (double *) alloc (sizeof (double) * (n + 1));
        if (! K[i])
          return sim_fail (this, "Out of memory");
      }
    if (! Xn || ! Xt)
      return sim_fail (this, "Out of memory");

    double span = o.tstop - o.t0;
    double hmax = o.hmax > 0 ? o.hmax : span / 200.0;
    double rtol = o.rtol > 0 ? o.rtol : 1e-4;
    double atol = o.atol > 0 ? o.atol : 1e-6;
    double expo = 1.0 / (T.q + 1);
    double t = o.t0;
    double h = o.h > 0 ? o.h : 0;   /* 0: choose automatically */
    long steps = 0, rejects = 0;

    for (;;)
      {
        mark_hits (t);
        outputs (t, 1);
        if (failed) return -1;
        record (t);
        if (failed) return -1;
        updates (t);
        if (failed) return -1;
        if (t >= o.tstop)
          break;
        if (poll && (steps & 255) == 0)
          poll (pollctx);

        memcpy (Xn, X, sizeof (double) * n);
        derivs (t);
        memcpy (K[0], DX, sizeof (double) * n);

        if (h <= 0)
          {
            /* starting step (Hairer, Norsett & Wanner, Sec. II.4) */
            double d0 = 0, d1 = 0;
            for (long j = 0; j < n; j++)
              {
                double sc = atol + rtol * fabs (Xn[j]);
                d0 += (Xn[j] / sc) * (Xn[j] / sc);
                d1 += (K[0][j] / sc) * (K[0][j] / sc);
              }
            d0 = sqrt (d0 / n);
            d1 = sqrt (d1 / n);
            h = (d0 < 1e-5 || d1 < 1e-5) ? 1e-6 : 0.01 * d0 / d1;
            if (h > hmax)
              h = hmax;
            if (h < 1e-10 * span)
              h = 1e-10 * span;
          }

        /* limit the step at events: stop time, sample hits, breakpoints */
        double tev = o.tstop;
        double th = next_hit (t);
        if (th < tev) tev = th;
        double tb = next_break (t);
        if (tb < tev) tev = tb;

        double hmin = o.hmin > 0 ? o.hmin : 16 * 2.2e-16 * (fabs (t) + 1);
        for (;;)
          {
            if (h > hmax)
              h = hmax;
            double hs = h;
            int hit_event = 0;
            if (t + hs >= tev - 1e-12 * (fabs (tev) + 1))
              {
                hs = tev - t;
                hit_event = 1;
              }

            for (int st = 1; st < T.s; st++)
              {
                for (long j = 0; j < n; j++)
                  {
                    double acc = 0;
                    for (int m = 0; m < st; m++)
                      acc += T.a[st][m] * K[m][j];
                    Xt[j] = Xn[j] + hs * acc;
                  }
                /* the last stages of a step that ends at an event are
                   evaluated exactly at the event time               */
                double ts = (T.c[st] == 1.0 && hit_event) ? tev
                                                          : t + T.c[st] * hs;
                eval_f (this, ts, Xt, K[st]);
                if (failed) return -1;
              }
            /* new solution and error estimate */
            double errn = 0;
            for (long j = 0; j < n; j++)
              {
                double xs = 0, es = 0;
                for (int m = 0; m < T.s; m++)
                  {
                    xs += T.b[m] * K[m][j];
                    es += T.e[m] * K[m][j];
                  }
                Xt[j] = Xn[j] + hs * xs;
                double big = fabs (Xn[j]) > fabs (Xt[j]) ? fabs (Xn[j])
                                                          : fabs (Xt[j]);
                double sc = atol + rtol * big;
                double r = hs * es / sc;
                errn += r * r;
              }
            errn = sqrt (errn / n);

            if (errn <= 1.0 || hs <= hmin)
              {
                if (hs <= hmin && errn > 1.0)
                  return sim_fail (this, "Step size too small (%g) at "
                                   "t = %g. The system may be stiff or "
                                   "have a discontinuity; try tighter "
                                   "settings or a fixed-step solver.",
                                   hs, t);
                memcpy (X, Xt, sizeof (double) * n);
                double fac = errn > 0 ? 0.9 * pow (errn, -expo) : 5.0;
                if (fac > 5.0) fac = 5.0;
                if (fac < 0.2) fac = 0.2;
                /* a step shortened by an event says nothing about the
                   natural step: keep the previous proposal then        */
                double hnew = hit_event ? h : hs * fac;
                t = hit_event ? tev : t + hs;
                h = hnew;
                break;
              }
            double fac = 0.9 * pow (errn, -expo);
            if (fac < 0.1) fac = 0.1;
            if (fac > 0.9) fac = 0.9;
            h = hs * fac;
            if (++rejects > o.maxsteps)
              return sim_fail (this, "Too many rejected steps");
          }
        if (++steps > o.maxsteps)
          return sim_fail (this, "Too many steps (%ld). Increase the "
                           "tolerances or the step limit.", steps);
      }
    return 0;
  }
}
