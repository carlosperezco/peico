## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT
##
## peico_dev_setup.m - use Peico from this folder WITHOUT installing it.
##
## Compiles the engine (only when a source file changed) and adds the
## needed folders to the path.  Ideal while developing:
##
##   >> run ("D:/ProyectosSW/DynamicsSim/tools/peico_dev_setup.m")
##   >> peico
##
## After changing C++ code just run it again.

root = fileparts (fileparts (mfilename ("fullpath")));
src  = fullfile (root, "src");
oct  = fullfile (src, "__peico_sim__.oct");

ccs = dir (fullfile (src, "engine", "*.cc"));
hs  = dir (fullfile (src, "engine", "*.h"));
srcs = {fullfile(src, "__peico_sim__.cc")};
for k = 1:numel (ccs)
  srcs{end+1} = fullfile (src, "engine", ccs(k).name);
endfor
deps = srcs;
for k = 1:numel (hs)
  deps{end+1} = fullfile (src, "engine", hs(k).name);
endfor

need = ! exist (oct, "file");
if (! need)
  d = dir (oct);
  t_oct = d.datenum;
  for k = 1:numel (deps)
    d = dir (deps{k});
    need = need || d.datenum > t_oct;
  endfor
endif

if (need)
  printf ("peico: compiling the engine...\n");
  ## the .oct file may be loaded from a previous build: release it
  clear __peico_sim__
  old = pwd ();
  unwind_protect
    cd (src);
    mkoctfile ("-o", oct, srcs{:});
  unwind_protect_cleanup
    cd (old);
  end_unwind_protect
  printf ("peico: engine compiled.\n");
endif

addpath (src);
addpath (fullfile (root, "inst"));
peico_libraries ("refresh");
printf ("peico %s ready (development copy in %s)\n", peico ("version"), root);
