## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT
##
## peico_run_tests.m - run every built-in test of the package.
##
##   >> pkg load peico      (or run tools/peico_dev_setup.m)
##   >> run ("D:/ProyectosSW/DynamicsSim/tools/peico_run_tests.m")
##
## Throws an error if any test fails (so the CI job fails too).

files = {"peico_libraries", "peico_sim", "peico_check", "peico_acker", ...
         "peico_save"};
nfail = 0;
for k = 1:numel (files)
  [npass, ntot] = test (files{k}, "quiet", stdout);
  printf ("%-16s %d of %d tests passed\n", files{k}, npass, ntot);
  if (npass < ntot)
    nfail += 1;
  endif
endfor
if (nfail)
  error ("peico: tests failed in %d file(s)", nfail);
endif
printf ("peico: all tests passed\n");
