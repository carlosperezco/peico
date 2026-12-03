# Peico - build of the C++ simulation engine
# SPDX-License-Identifier: MIT
#
# "pkg install" runs "make" here with the default target and then copies
# the resulting .oct file.  Every .cc file in engine/ is compiled, so new
# block kernels only need to be registered in engine/peico_registry.cc.
#
# mkoctfile uses the optimization flags Octave was built with (usually -O2).
# For a faster local build:   make PEICO_CXXFLAGS="-O3 -march=native"
# (not for distribution: -march=native ties the binary to your CPU)

MKOCTFILE ?= mkoctfile

SRC := __peico_sim__.cc $(wildcard engine/*.cc)
HDR := $(wildcard engine/*.h)

all: __peico_sim__.oct

__peico_sim__.oct: $(SRC) $(HDR)
	$(if $(PEICO_CXXFLAGS),CXXFLAGS="$(PEICO_CXXFLAGS)",) $(MKOCTFILE) -o $@ $(SRC)

# Standalone tests of the engine (no Octave needed): make test-engine
test-engine: test/test_engine.cc $(wildcard engine/*.cc) $(HDR)
	$(CXX) -O2 -Iengine -o test_engine test/test_engine.cc $(wildcard engine/*.cc)
	./test_engine

clean:
	$(RM) *.o engine/*.o *.oct test_engine test_engine.exe

.PHONY: all clean test-engine
