/*
 * Peico - block diagram simulation for GNU Octave
 * Copyright (c) 2026 Carlos N. Perez M. - DonatellaTech
 * SPDX-License-Identifier: MIT
 *
 * __peico_sim__.cc : the only file that talks to Octave.
 *
 * It converts the "compiled model" struct prepared by peico_compile.m
 * into an engine Sim, runs it and returns the recorded data.  Users do
 * not call this function directly; use peico_sim.
 */
#include <octave/oct.h>
#include <octave/interpreter.h>

#include <cstdio>
#include <cstring>

#include "engine/peico_engine.h"

using namespace peico;

namespace
{
  struct HostCtx
  {
    Cell fcn;      /* function handles of "octfcn" blocks */
    Sim *sim;
    octave::interpreter *interp;
  };

  /* y = f(t, u) for an Octave function block */
  int ext_call (void *ctx, int blk, double t, const double *u, int nu,
                double *y, int ny)
  {
    HostCtx *h = static_cast<HostCtx *> (ctx);
    ColumnVector uu (nu);
    for (int j = 0; j < nu; j++)
      uu(j) = u[j];
    octave_value_list in;
    in(0) = t;
    in(1) = uu;
    octave_value_list out = h->interp->feval (h->fcn(blk), in, 1);
    if (out.length () < 1)
      {
        snprintf (h->sim->err, sizeof (h->sim->err),
                  "the function returned no value");
        return -1;
      }
    NDArray a = out(0).array_value ();
    if (a.numel () != ny)
      {
        snprintf (h->sim->err, sizeof (h->sim->err),
                  "the function returned %ld values but the block output "
                  "width is %d", (long) a.numel (), ny);
        return -1;
      }
    const double *d = a.data ();
    for (int j = 0; j < ny; j++)
      y[j] = d[j];
    return 0;
  }

  void poll_quit (void *)
  {
    octave_quit ();     /* lets Ctrl-C stop a long simulation */
  }

  octave_value field (const octave_scalar_map& m, const char *name)
  {
    if (! m.isfield (name))
      error ("__peico_sim__: missing field '%s'", name);
    return m.getfield (name);
  }

  double dfield (const octave_scalar_map& m, const char *name, double def)
  {
    return m.isfield (name) ? m.getfield (name).double_value () : def;
  }
}

DEFMETHOD_DLD (__peico_sim__, interp, args, ,
           "-*- texinfo -*-\n\
@deftypefn {} {@var{R} =} __peico_sim__ (@var{C})\n\
Internal function of the Peico package: run a compiled model.\n\
Use @code{peico_sim} instead.\n\
@end deftypefn")
{
  if (args.length () == 1 && args(0).is_string ()
      && args(0).string_value () == "kernels")
    {
      /* list of compiled kernels (used by the tests) */
      Cell names (kernel_count (), 1);
      for (int i = 0; i < kernel_count (); i++)
        names(i) = std::string (kernel_at (i)->name);
      return ovl (names);
    }
  if (args.length () != 1 || ! args(0).isstruct ())
    print_usage ();

  octave_scalar_map C = args(0).scalar_map_value ();

  Cell kernel = field (C, "kernel").cell_value ();
  Cell name   = field (C, "name").cell_value ();
  Cell rp     = field (C, "rp").cell_value ();
  Cell ip     = field (C, "ip").cell_value ();
  NDArray nin   = field (C, "nin").array_value ();
  NDArray nout  = field (C, "nout").array_value ();
  NDArray Ts    = field (C, "Ts").array_value ();
  Matrix  links = field (C, "links").matrix_value ();
  std::string mode = C.isfield ("mode") ? C.getfield ("mode").string_value ()
                                        : std::string ("sim");

  int nb = kernel.numel ();
  if (name.numel () != nb || rp.numel () != nb || ip.numel () != nb
      || nin.numel () != nb || nout.numel () != nb || Ts.numel () != nb)
    error ("__peico_sim__: inconsistent block data");

  Sim S;
  HostCtx host;
  host.sim = &S;
  host.interp = &interp;
  if (C.isfield ("fcn"))
    {
      host.fcn = C.getfield ("fcn").cell_value ();
      if (host.fcn.numel () != nb)
        error ("__peico_sim__: inconsistent function data");
      S.ext = ext_call;
      S.extctx = &host;
    }
  S.poll = poll_quit;

  S.create (nb);
  for (int i = 0; i < nb && ! S.failed; i++)
    {
      NDArray r = rp(i).isempty () ? NDArray () : rp(i).array_value ();
      NDArray p = ip(i).isempty () ? NDArray () : ip(i).array_value ();
      int np = p.numel ();
      OCTAVE_LOCAL_BUFFER (int, ipv, np + 1);
      for (int j = 0; j < np; j++)
        ipv[j] = (int) p(j);
      std::string k = kernel(i).string_value ();
      std::string n = name(i).string_value ();
      S.set_block (i, k.c_str (), n.c_str (), (int) nin(i), (int) nout(i),
                   r.data (), r.numel (), ipv, np, Ts(i));
    }

  if (links.numel () > 0 && links.columns () != 4)
    error ("__peico_sim__: links must have 4 columns");
  for (octave_idx_type l = 0; l < links.rows () && ! S.failed; l++)
    S.connect ((int) links(l, 0) - 1, (int) links(l, 1) - 1,
               (int) links(l, 2) - 1, (int) links(l, 3) - 1);

  if (S.compile () != 0)
    error_with_id ("peico:model", "%s", S.err);

  /* information useful for the editor: widths, order, states */
  Cell widths (nb, 1);
  for (int i = 0; i < nb; i++)
    {
      RowVector w (S.blocks[i].nout);
      for (int k = 0; k < S.blocks[i].nout; k++)
        w(k) = S.blocks[i].out_w[k];
      widths(i) = w;
    }
  RowVector order (nb);
  for (int j = 0; j < nb; j++)
    order(j) = S.order[j] + 1;

  octave_scalar_map R;
  R.assign ("widths", widths);
  R.assign ("order", order);
  R.assign ("nstates", (double) S.nx);

  if (mode == "check")
    return ovl (R);

  Options o;
  std::string solver = field (C, "solver").string_value ();
  o.solver = solver_from_name (solver.c_str ());
  if (o.solver < 0)
    error ("peico: unknown solver '%s'", solver.c_str ());
  o.t0       = dfield (C, "t0", 0);
  o.tstop    = dfield (C, "tstop", 10);
  o.h        = dfield (C, "h", 0);
  o.rtol     = dfield (C, "rtol", 1e-4);
  o.atol     = dfield (C, "atol", 1e-6);
  o.hmax     = dfield (C, "hmax", 0);
  o.hmin     = dfield (C, "hmin", 0);
  o.maxsteps = (long) dfield (C, "maxsteps", 5e7);

  if (S.run (o) != 0)
    error_with_id ("peico:sim", "%s", S.err);

  Cell rec (nb, 1);
  for (int i = 0; i < nb; i++)
    {
      Block &b = S.blocks[i];
      if (! (b.k->flags & KF_RECORD))
        continue;
      Recorder &r = b.rec;
      ColumnVector t (r.n);
      Matrix y (r.n, r.w);
      for (long s = 0; s < r.n; s++)
        {
          t(s) = r.t[s];
          for (int j = 0; j < r.w; j++)
            y(s, j) = r.y[s * r.w + j];
        }
      octave_scalar_map m;
      m.assign ("time", t);
      m.assign ("data", y);
      rec(i) = m;
    }
  R.assign ("rec", rec);
  return ovl (R);
}
