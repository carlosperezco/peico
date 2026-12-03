## Copyright (C) 2026 Carlos N. Perez M. - DonatellaTech
## SPDX-License-Identifier: MIT
##
## peico_make_release.m - build the package archive peico-<version>.tar.gz
##
##   >> run ("D:/ProyectosSW/DynamicsSim/tools/peico_make_release.m")
##
## The archive is created in the parent folder of this repository and
## contains only what "pkg install" needs (no .git, no compiled files).
## Then:   pkg install D:/ProyectosSW/peico-0.1.0.tar.gz

root = fileparts (fileparts (mfilename ("fullpath")));

## version from DESCRIPTION
desc = fileread (fullfile (root, "DESCRIPTION"));
tok = regexp (desc, '(?m)^Version:\s*(\S+)', "tokens", "once");
ver = tok{1};
name = sprintf ("peico-%s", ver);

stage = fullfile (tempdir (), sprintf ("peico_release_%d", round (rand () * 1e9)));
dst = fullfile (stage, name);
mkdir (stage);
mkdir (dst);

items = {"DESCRIPTION", "COPYING", "NEWS", "INDEX", "README.md", ...
         "inst", "src", "doc"};
for k = 1:numel (items)
  s = fullfile (root, items{k});
  if (exist (s, "file") || exist (s, "dir"))
    copyfile (s, fullfile (dst, items{k}));
  endif
endfor

## remove build products that may exist in a development copy
junk = [glob(fullfile (dst, "src", "*.o")); glob(fullfile (dst, "src", "*.oct"));
        glob(fullfile (dst, "src", "engine", "*.o"));
        glob(fullfile (dst, "src", "test_engine*"))];
for k = 1:numel (junk)
  delete (junk{k});
endfor

out = fullfile (fileparts (root), [name ".tar.gz"]);
old = pwd ();
unwind_protect
  cd (stage);
  tarfile = fullfile (stage, [name ".tar"]);
  tar (tarfile, name);
  gzip (tarfile, stage);
  movefile ([tarfile ".gz"], out);
unwind_protect_cleanup
  cd (old);
  crr = confirm_recursive_rmdir (false);
  rmdir (stage, "s");
  confirm_recursive_rmdir (crr);
end_unwind_protect

h = hash ("sha256", fileread (out));
printf ("Created %s\nsha256: %s\n", out, h);
