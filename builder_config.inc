#      builder_config.inc

#      Edit sections 1,2,3,4 in order to configure compilation and linking.

# This file is sourced by builder_ogstm_bfm.sh, which uses its variables; the
# module file chosen in section 3 cannot be followed by shellcheck
# shellcheck disable=SC2034,SC1090

###################################################################
#  Section 1. Choose the *.inc file, with the definition of compiler flags, to be included in Makefile
#
#             This is a machine dependent operation. The file
#             ARCH.OS.COMPILER[DEBUG].inc (here x86_64.LINUX.intel.inc) is
#             searched in bfm/compilers and in Forward_Adjoint/src, and in 3DVar
#             with DEBUG_OCEANVAR instead of DEBUG; ogstm and OASIM use cmake,
#             with flags chosen from OGSTM_COMPILER and DEBUG.

OGSTM_ARCH=x86_64
OGSTM_OS=LINUX

# Choose either `gfortran` or `intel`
OGSTM_COMPILER=intel
# OGSTM_COMPILER=gfortran

DEBUG= # this is the choice for production flags
#DEBUG=.dbg   # this is the one for debug flags

###################################################################
#  Section 2. Use of OpenMP threads, to improve the parallelization of ogstm.
# Uncomment only one of these lines:
# export OPENMP_FLAG=-fopenmp  # OpenMP activated
export OPENMP_FLAG= # OpenMP deactivated

###################################################################
# Section 3.  Module loads (and set of environment variables)

# This is a machine dependent operation. Modules are usually used on clusters.
# Users can write their own module file: there are some examples in the directories below.
# Please do not uncomment more than one of the MODULEFILE lines below: the chosen
# file is sourced at the end of this section.
# Warning: this choice must be consistent with Section 1.

# CINECA G100 cluster, with the Intel compilers
export MODULEFILE=$PWD/ogstm/compilers/machine_modules/g100.intel

# CINECA Leonardo cluster, with the Intel compilers
# export MODULEFILE=$PWD/ogstm/compilers/machine_modules/leonardo.intel

# Standard Ubuntu 26.04 machine, with the GNU compilers, OpenMPI and the libraries
# of the Ubuntu packages. It does not use modules: it only defines some environment
# variables. ($PWD is CODE_DIR here: use modelbuild_dir for the files in ModelBuild)
# export MODULEFILE=$(modelbuild_dir)/machines/ubuntu26

# Load the chosen file (nothing is loaded if all the lines above are commented)
[ -n "$MODULEFILE" ] && source "$MODULEFILE"

###################################################################
# Section 4.  Oceanvar inclusion in model
# Set OCEANVAR=true         to include oceanvar.
#     DEBUG_OCEANVAR=.dbg   to use debug flags

OCEANVAR=true
DEBUG_OCEANVAR=
###################################################################
