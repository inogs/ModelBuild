#! /bin/bash

#      builder_ogstm_bfm.sh

#      Edit the file builder_config.inc in this directory to configure compilation and linking
#      (the file is ignored when the build is part of an OPA chain)

# is_chain_compilation and the other functions shared with the downloader
source "$(dirname "${BASH_SOURCE[0]}")/chain_utils.sh"


usage() {
echo "SYNOPSIS"
echo "Build ogstm, with BFM, Forward_Adjoint, OASIM and 3DVar"
echo "builder_ogstm_bfm.sh [ CODE_DIR ]"
echo ""
echo " CODE_DIR is the directory that contains the codes, as downloaded by"
echo " downloader_ogstm_bfm.sh (bfm, ogstm, Forward_Adjoint, OASIM, 3DVar)."
echo " Without it, the codes are searched in the HOST directory of the chain"
echo " (\$OPA_HOME/HOST/\$OPA_HOSTNAME) when the build is part of an OPA chain,"
echo " in the current directory otherwise."
echo "EXAMPLE"
echo " ./builder_ogstm_bfm.sh \$HOME/MODEL_CODE"
}

if [ $# -gt 1 ] ; then
   usage
   exit 1
fi
if [ "$1" == -h ] || [ "$1" == --help ] ; then
   usage
   exit 0
fi

# Where the codes are: the directory given as argument, if any; otherwise the
# HOST directory of the chain when the build is part of an OPA chain, the
# current working directory in the other cases (the same logic of the
# downloader)
if [ $# -eq 1 ] ; then
   if [ ! -d "$1" ] ; then
      echo "ERROR: $1 is not a directory" >&2
      exit 1
   fi
   # absolute path, since the script moves among directories
   CODE_DIR=$(cd "$1" && pwd) || exit 1
elif is_chain_compilation ; then
   CODE_DIR=$OPA_HOME/HOST/$OPA_HOSTNAME
else
   CODE_DIR=$PWD
fi
echo "CODE_DIR= $CODE_DIR"

BFMDIR=$CODE_DIR/bfm
OGSTMDIR=$CODE_DIR/ogstm
BIOPTIMOD_3STREAM_DIR=$CODE_DIR/Forward_Adjoint
OASIM_DIR=$CODE_DIR/OASIM
VAR3D_DIR=$CODE_DIR/3DVar

# The configuration is read from CODE_DIR, so that the paths relative to the
# working directory in builder_config.inc (e.g. the module file in ogstm/) are
# relative to the codes
cd "$CODE_DIR" || exit 1

if is_chain_compilation ; then
   # The configuration comes from the variables of the chain; the environment
   # (compilers and libraries) is the one of the chain, so no module is loaded
   OGSTM_ARCH=$OPA_ARCH
   OGSTM_OS=${OPA_OS^^}    # the names of the *.inc files use LINUX, the chain linux
   OGSTM_COMPILER=$OPA_COMPILER
   DEBUG=
   export OPENMP_FLAG=
   OCEANVAR=true
   DEBUG_OCEANVAR=
   # The *.inc files for the chain are the ones with this suffix
   CHAIN_INC_SUFFIX=.opa_chain
   # Compilers, cmake and libraries of the spack environment of the chain, as
   # the module file would set them; they are needed by cmake for ogstm (the
   # *.inc files of the other components set them by themselves)
   SPACK_VIEW=$OPA_HOME/HOST/$OPA_HOSTNAME/spack_env/.spack-env/view
   export I_MPI_ROOT=$SPACK_VIEW/mpi/latest
   export PATH=$SPACK_VIEW/oneapi-compilers/compiler/latest/bin:$I_MPI_ROOT/bin:$SPACK_VIEW/bin:$PATH
   for LIBNAME in NETCDF NETCDFF PNETCDF PETSC ; do
      export ${LIBNAME}_INC=$SPACK_VIEW/include
      export ${LIBNAME}_LIB=$SPACK_VIEW/lib
   done
else
   source "$(modelbuild_dir)/builder_config.inc"
fi


# -------------- 3d_var _____
build_3dvar() {
# Compiles 3DVar in VAR3D_DIR, using as compiler.inc the *.inc file chosen by
# OGSTM_ARCH, OGSTM_OS, OGSTM_COMPILER, DEBUG_OCEANVAR (and CHAIN_INC_SUFFIX in
# an OPA chain); exports DA_INC, needed by the build of ogstm.
local inc_file=${OGSTM_ARCH}.${OGSTM_OS}.${OGSTM_COMPILER}${DEBUG_OCEANVAR}${CHAIN_INC_SUFFIX}.inc

echo "---------- Building 3DVar in $VAR3D_DIR"
if ! cd "$VAR3D_DIR" ; then
   echo "ERROR: cannot enter the 3DVar directory $VAR3D_DIR" >&2
   echo "       Has 3DVar been downloaded in $CODE_DIR?" >&2
   exit 1
fi

if [ ! -f "$inc_file" ] ; then
   echo "ERROR: compiler file for 3DVar not found: $VAR3D_DIR/$inc_file" >&2
   echo "       Its name is ARCH.OS.COMPILER[DEBUG_OCEANVAR][CHAIN_INC_SUFFIX].inc, with" >&2
   echo "       OGSTM_ARCH='$OGSTM_ARCH' OGSTM_OS='$OGSTM_OS' OGSTM_COMPILER='$OGSTM_COMPILER'" >&2
   echo "       DEBUG_OCEANVAR='$DEBUG_OCEANVAR' CHAIN_INC_SUFFIX='$CHAIN_INC_SUFFIX'" >&2
   if is_chain_compilation ; then
      echo "       (values set by the OPA chain)" >&2
   else
      echo "       (values set in $(modelbuild_dir)/builder_config.inc)" >&2
   fi
   echo "       Compiler files available in $VAR3D_DIR:" >&2
   for f in "$VAR3D_DIR"/*.inc ; do
      [ -e "$f" ] && [ "${f##*/}" != compiler.inc ] && echo "         ${f##*/}" >&2
   done
   exit 1
fi

# compiler.inc must be an exact copy of the chosen file: a failed copy would
# leave an old compiler.inc in place, and make would silently use it
if ! cp "$inc_file" compiler.inc || ! cmp -s "$inc_file" compiler.inc ; then
   echo "ERROR: cannot create $VAR3D_DIR/compiler.inc from $VAR3D_DIR/$inc_file" >&2
   exit 1
fi
echo "compiler.inc <- $inc_file"

# make clean
if ! gmake ; then
   echo "ERROR: compilation of 3DVar failed in $VAR3D_DIR" >&2
   exit 1
fi
export DA_INC=$PWD
echo DA_INC= $DA_INC
}

if [ "$OCEANVAR" == true ] ; then
   build_3dvar
fi

# ----------- BFM library ---------------------
# Only BFM v5 is supported (BFMv2 is obsolete); BFMversion is used by the cmake
# of ogstm (-Dbfmv5=ON) and by the generation of the namelists
BFMversion=bfmv5

build_bfm() {
# Configures and compiles BFM (preset OGS_PELAGIC) in BFMDIR, producing
# BFMDIR/lib/libbfm.a; the *.inc file in BFMDIR/compilers is chosen by
# OGSTM_ARCH, OGSTM_OS, OGSTM_COMPILER, DEBUG (and CHAIN_INC_SUFFIX in an OPA
# chain). Exports BFM_INC and BFM_LIB, needed by the build of ogstm.
# Note: BFM modifies files tracked by its repository: the ARCH line of the
# configuration file (below) and the sources generated by bfm_configure.sh.
local inc_file=${OGSTM_ARCH}.${OGSTM_OS}.${OGSTM_COMPILER}${DEBUG}${CHAIN_INC_SUFFIX}.inc
local conf_file=$BFMDIR/build/configurations/OGS_PELAGIC/configuration
local bfm_lib=$BFMDIR/lib/libbfm.a

echo "---------- Building BFM in $BFMDIR"
if [ ! -d "$BFMDIR/build" ] ; then
   echo "ERROR: BFM not found: $BFMDIR/build is not a directory" >&2
   echo "       Has BFM been downloaded in $CODE_DIR?" >&2
   exit 1
fi

if [ ! -f "$BFMDIR/compilers/$inc_file" ] ; then
   echo "ERROR: compiler file for BFM not found: $BFMDIR/compilers/$inc_file" >&2
   echo "       Its name is ARCH.OS.COMPILER[DEBUG][CHAIN_INC_SUFFIX].inc, with" >&2
   echo "       OGSTM_ARCH='$OGSTM_ARCH' OGSTM_OS='$OGSTM_OS' OGSTM_COMPILER='$OGSTM_COMPILER'" >&2
   echo "       DEBUG='$DEBUG' CHAIN_INC_SUFFIX='$CHAIN_INC_SUFFIX'" >&2
   if is_chain_compilation ; then
      echo "       (values set by the OPA chain)" >&2
   else
      echo "       (values set in $(modelbuild_dir)/builder_config.inc)" >&2
   fi
   echo "       Compiler files available in $BFMDIR/compilers:" >&2
   ls -1 "$BFMDIR"/compilers/*.inc 2>/dev/null | sed 's|.*/|         |' >&2
   exit 1
fi

# The compiler file is selected by the ARCH line of the configuration file,
# that must be exactly one line of the form "ARCH = '...'"
if [ ! -f "$conf_file" ] ; then
   echo "ERROR: BFM configuration file not found: $conf_file" >&2
   exit 1
fi
if [ "$(grep -cE "^[[:space:]]*ARCH[[:space:]]*=" "$conf_file")" -ne 1 ] ; then
   echo "ERROR: expected exactly one line \"ARCH = '...'\" in $conf_file" >&2
   exit 1
fi
sed -i -E "s|^([[:space:]]*)ARCH[[:space:]]*=.*|\1ARCH    = '$inc_file'|" "$conf_file"
if ! grep -qE "^[[:space:]]*ARCH[[:space:]]*=[[:space:]]*'$inc_file'" "$conf_file" ; then
   echo "ERROR: cannot set ARCH = '$inc_file' in $conf_file" >&2
   exit 1
fi
echo "ARCH = '$inc_file' in $conf_file"

# bfm_configure.sh can report an error and still exit with status 0: the build
# is successful only if a new libbfm.a has been produced
rm -f "$bfm_lib"
cd "$BFMDIR/build" || exit 1
./bfm_configure.sh -gcv -o ../lib/libbfm.a -p OGS_PELAGIC
local status=$?
if [ $status -ne 0 ] || [ ! -f "$bfm_lib" ] ; then
   echo "ERROR: compilation of BFM failed (exit status $status), $bfm_lib not produced" >&2
   echo "       See the log of bfm_configure.sh in $BFMDIR/build/Logs/" >&2
   exit 1
fi

export BFM_INC=${BFMDIR}/include
export BFM_LIB=${BFMDIR}/lib
echo BFM_LIB= $BFM_LIB
}

build_bfm

###### BIOPTIMOD SECTION ###############
build_forward_adjoint() {
# Compiles Forward_Adjoint (BIOPTIMOD 3-stream radiative model) in
# BIOPTIMOD_3STREAM_DIR/src, using as compiler.inc the *.inc file chosen by
# OGSTM_ARCH, OGSTM_OS, OGSTM_COMPILER, DEBUG (and CHAIN_INC_SUFFIX in an OPA
# chain). The Makefile copies libadj.a in ../lib and the *.mod files in
# ../include. Exports BIOPTIMOD_3STREAM_INCLUDE and BIOPTIMOD_3STREAM_LIBRARY,
# needed by the build of ogstm.
local src_dir=$BIOPTIMOD_3STREAM_DIR/src
local inc_file=${OGSTM_ARCH}.${OGSTM_OS}.${OGSTM_COMPILER}${DEBUG}${CHAIN_INC_SUFFIX}.inc
local adj_lib=$BIOPTIMOD_3STREAM_DIR/lib/libadj.a

echo "---------- Building Forward_Adjoint in $src_dir"
if ! cd "$src_dir" ; then
   echo "ERROR: cannot enter the Forward_Adjoint directory $src_dir" >&2
   echo "       Has Forward_Adjoint been downloaded in $CODE_DIR?" >&2
   exit 1
fi

if [ ! -f "$inc_file" ] ; then
   echo "ERROR: compiler file for Forward_Adjoint not found: $src_dir/$inc_file" >&2
   echo "       Its name is ARCH.OS.COMPILER[DEBUG][CHAIN_INC_SUFFIX].inc, with" >&2
   echo "       OGSTM_ARCH='$OGSTM_ARCH' OGSTM_OS='$OGSTM_OS' OGSTM_COMPILER='$OGSTM_COMPILER'" >&2
   echo "       DEBUG='$DEBUG' CHAIN_INC_SUFFIX='$CHAIN_INC_SUFFIX'" >&2
   if is_chain_compilation ; then
      echo "       (values set by the OPA chain)" >&2
   else
      echo "       (values set in $(modelbuild_dir)/builder_config.inc)" >&2
   fi
   echo "       Compiler files available in $src_dir:" >&2
   for f in "$src_dir"/*.inc ; do
      [ -e "$f" ] && [ "${f##*/}" != compiler.inc ] && echo "         ${f##*/}" >&2
   done
   exit 1
fi

# compiler.inc must be an exact copy of the chosen file: a failed copy would
# leave an old compiler.inc in place, and make would silently use it
if ! cp "$inc_file" compiler.inc || ! cmp -s "$inc_file" compiler.inc ; then
   echo "ERROR: cannot create $src_dir/compiler.inc from $src_dir/$inc_file" >&2
   exit 1
fi
echo "compiler.inc <- $inc_file"

if ! make ; then
   echo "ERROR: compilation of Forward_Adjoint failed in $src_dir" >&2
   exit 1
fi

# The rule of libadj.a copies the library and the modules only when it runs:
# remove the old archives, so that it always runs and an old library is never
# taken for a new one
rm -f libadj.a "$adj_lib"
if ! make libadj.a ; then
   echo "ERROR: creation of libadj.a failed in $src_dir" >&2
   exit 1
fi
if [ ! -f "$adj_lib" ] ; then
   echo "ERROR: $adj_lib not produced by make libadj.a in $src_dir" >&2
   exit 1
fi
if ! ls "$BIOPTIMOD_3STREAM_DIR"/include/*.mod > /dev/null 2>&1 ; then
   echo "ERROR: no Fortran module (*.mod) in $BIOPTIMOD_3STREAM_DIR/include" >&2
   exit 1
fi

export BIOPTIMOD_3STREAM_INCLUDE=$BIOPTIMOD_3STREAM_DIR/include
export BIOPTIMOD_3STREAM_LIBRARY=$BIOPTIMOD_3STREAM_DIR/lib
echo BIOPTIMOD_3STREAM_LIBRARY= $BIOPTIMOD_3STREAM_LIBRARY
}

build_forward_adjoint

##########################################


## OASIM SECTION #####
build_oasim() {
# Configures (with cmake, through one of the build_*.sh scripts of OASIM) and
# compiles OASIM in OASIM_DIR/builds/<version>_<compiler>, producing the shared
# library OASIMlib/liboasim.so and the modules in modules/. Exports
# OASIM_ATM_INCLUDE and OASIM_ATM_LIBRARY, needed by the build of ogstm.
local compilername version build_script build_dir

echo "---------- Building OASIM in $OASIM_DIR"
if ! cd "$OASIM_DIR" ; then
   echo "ERROR: cannot enter the OASIM directory $OASIM_DIR" >&2
   echo "       Has OASIM been downloaded in $CODE_DIR?" >&2
   exit 1
fi

# The build scripts of OASIM name the GNU compiler gcc
case "$OGSTM_COMPILER" in
   gfortran) compilername=gcc ;;
   intel)    compilername=intel ;;
   *)
      echo "ERROR: compiler '$OGSTM_COMPILER' not supported for OASIM (only gfortran or intel)" >&2
      exit 1 ;;
esac
if [ "$DEBUG" == .dbg ] ; then
   version=debug
else
   version=release
fi

build_script=build_${version}_${compilername}${CHAIN_INC_SUFFIX}.sh
build_dir=$OASIM_DIR/builds/${version}_${compilername}
if [ ! -f "$build_script" ] ; then
   echo "ERROR: build script for OASIM not found: $OASIM_DIR/$build_script" >&2
   echo "       Its name is build_VERSION_COMPILER[CHAIN_INC_SUFFIX].sh, with VERSION='$version'" >&2
   echo "       (from DEBUG='$DEBUG') and COMPILER='$compilername' (from OGSTM_COMPILER='$OGSTM_COMPILER')" >&2
   echo "       Build scripts available in $OASIM_DIR:" >&2
   ls -1 "$OASIM_DIR"/build_*.sh 2>/dev/null | sed 's|.*/|         |' >&2
   exit 1
fi

# The script removes and recreates build_dir, then runs cmake in it
if ! bash "$build_script" ; then
   echo "ERROR: configuration of OASIM failed: $OASIM_DIR/$build_script" >&2
   exit 1
fi
if ! cd "$build_dir" ; then
   echo "ERROR: $build_script did not create the build directory $build_dir" >&2
   exit 1
fi
if ! make ; then
   echo "ERROR: compilation of OASIM failed in $build_dir" >&2
   exit 1
fi
if [ ! -f "$build_dir/OASIMlib/liboasim.so" ] ; then
   echo "ERROR: $build_dir/OASIMlib/liboasim.so not produced" >&2
   exit 1
fi
if ! ls "$build_dir"/modules/*.mod > /dev/null 2>&1 ; then
   echo "ERROR: no Fortran module (*.mod) in $build_dir/modules" >&2
   exit 1
fi

export OASIM_ATM_INCLUDE=$build_dir/modules
export OASIM_ATM_LIBRARY=$build_dir/OASIMlib
echo OASIM_ATM_LIBRARY= $OASIM_ATM_LIBRARY
}

build_oasim

##########################

build_ogstm() {
# Configures with cmake and compiles ogstm in CODE_DIR/OGSTM_BUILD (or
# CODE_DIR/OGSTM_BUILD_DBG for a debug build), producing the executable ogstm.xx.
# It uses the libraries of the other components, through the variables exported
# by the previous build_* functions. OGSTM_BLD_DIR is global: it is used also
# for the links of the OPA chain.
local cmake_file cmake_commons build_type

echo "---------- Building ogstm in $OGSTMDIR"
if [ ! -d "$OGSTMDIR" ] ; then
   echo "ERROR: the ogstm directory $OGSTMDIR does not exist" >&2
   echo "       Has ogstm been downloaded in $CODE_DIR?" >&2
   exit 1
fi

if [ "$DEBUG" == .dbg ] ; then
   build_type=Debug
   OGSTM_BLD_DIR=OGSTM_BUILD_DBG
else
   build_type=Release
   OGSTM_BLD_DIR=OGSTM_BUILD
fi

# With the data assimilation (3DVar), ogstm is linked also to PETSc and PnetCDF
if [ "$OCEANVAR" == true ] ; then
   cmake_file=DataAssimilation.cmake
else
   cmake_file=GeneralCmake.cmake
fi
if [ ! -f "$OGSTMDIR/$cmake_file" ] ; then
   echo "ERROR: cmake file of ogstm not found: $OGSTMDIR/$cmake_file" >&2
   echo "       (chosen from OCEANVAR='$OCEANVAR')" >&2
   exit 1
fi
# CMakeLists.txt is in the .gitignore of ogstm
cp "$OGSTMDIR/$cmake_file" "$OGSTMDIR/CMakeLists.txt" || exit 1

if is_chain_compilation ; then
   # Intel oneAPI: ifx and icx, with the Intel MPI wrapper mpiifx
   cmake_commons="-DMPI_Fortran_COMPILER=mpiifx -DCMAKE_Fortran_COMPILER=ifx -DCMAKE_C_COMPILER=icx"
   # The dependencies are searched only among the files of ogstm: the Fortran
   # scanner of cmake does not understand the include guards of the PETSc
   # headers (#if !defined(...)), and it would include them recursively forever.
   # The cmake files of ogstm set it as well: this flag is kept for the releases
   # of ogstm that do not
   cmake_commons+=" -DCMAKE_DEPENDS_IN_PROJECT_ONLY=ON"
else
   case "$OGSTM_COMPILER" in
      intel)    cmake_commons="-DMPI_Fortran_COMPILER=mpiifort -DCMAKE_C_COMPILER=icc" ;;
      gfortran) cmake_commons="-DMPI_Fortran_COMPILER=mpif90 -DCMAKE_C_COMPILER=gcc" ;;
      *)
         echo "ERROR: compiler '$OGSTM_COMPILER' not supported for ogstm (only gfortran or intel)" >&2
         exit 1 ;;
   esac
fi
cmake_commons+=" -DCMAKE_VERBOSE_MAKEFILE=ON -DCMAKE_BUILD_TYPE=$build_type"
cmake_commons+=" -DNETCDF_INCLUDES_C=$NETCDF_INC -DNETCDF_LIBRARIES_C=$NETCDF_LIB/libnetcdf.so"
cmake_commons+=" -DNETCDFF_INCLUDES_F90=$NETCDFF_INC -DNETCDFF_LIBRARIES_F90=$NETCDFF_LIB/libnetcdff.so"
cmake_commons+=" -D${BFMversion}=ON"

# Variables read by the Find*.cmake modules of ogstm (in ogstm/cmake)
export BFM_INCLUDE=$BFM_INC
export BFM_LIBRARY=$BFM_LIB
if [ "$OCEANVAR" == true ] ; then
   # libvar_3d.a and the modules of 3DVar are both in the 3DVar directory
   export DA_INCLUDE=$DA_INC
   export DA_LIBRARY=$DA_INC
   cmake_commons+=" -DPETSC_LIBRARIES=$PETSC_LIB/libpetsc.so -DPNETCDF_LIBRARIES=$PNETCDF_LIB/libpnetcdf.a"
fi

mkdir -p "$CODE_DIR/$OGSTM_BLD_DIR" || exit 1
cd "$CODE_DIR/$OGSTM_BLD_DIR" || exit 1
echo cmake "$OGSTMDIR" $cmake_commons
if ! cmake "$OGSTMDIR" $cmake_commons ; then
   echo "ERROR: cmake configuration of ogstm failed in $CODE_DIR/$OGSTM_BLD_DIR" >&2
   echo "       (see $CODE_DIR/$OGSTM_BLD_DIR/CMakeFiles/CMakeConfigureLog.yaml)" >&2
   exit 1
fi
if ! make ; then
   echo "ERROR: compilation of ogstm failed in $CODE_DIR/$OGSTM_BLD_DIR" >&2
   exit 1
fi
if [ ! -x "$CODE_DIR/$OGSTM_BLD_DIR/ogstm.xx" ] ; then
   echo "ERROR: $CODE_DIR/$OGSTM_BLD_DIR/ogstm.xx not produced" >&2
   exit 1
fi
echo "ogstm executable: $CODE_DIR/$OGSTM_BLD_DIR/ogstm.xx"
}

build_ogstm

# In an OPA chain the executable is used from $OPA_HOME/HOST/$OPA_HOSTNAME/bin,
# through a symbolic link: a new build updates it immediately
if is_chain_compilation ; then
   mkdir -p $OPA_HOME/HOST/$OPA_HOSTNAME/bin
   ln -sfn $OGSTMDIR/../$OGSTM_BLD_DIR/ogstm.xx $OPA_HOME/HOST/$OPA_HOSTNAME/bin/ogstm.xx
   # Scripts for the generation of the float misfits, launched by the chain as
   # $OPA_BINDIR/Float_misfit_gen.sh (OPA_BINDIR is the same bin directory) in
   # the model_python job; Float_misfit_gen.sh calls the python scripts from
   # $OPA_BINDIR as well
   OGSTM_FLOATPRE=$OGSTMDIR/src/DA/external_scripts/float_preproc
   for SCRIPTNAME in Float_misfit_gen.sh float_extractor.py preproc.py merge_arg_mis.py ; do
      ln -sfn $OGSTM_FLOATPRE/$SCRIPTNAME $OPA_HOME/HOST/$OPA_HOSTNAME/bin/$SCRIPTNAME
   done
fi

##########################

generate_namelists() {
# Generates the namelists of ogstm in OGSTMDIR/ready_for_model_namelists: the
# ones of ogstm (src/namelists), the *.nml of BFM and namelist.passivetrc,
# produced by ogstm_namelist_gen.py (in OGSTMDIR/bfmv5) from the one of BFM.
# Note: OGSTMDIR/bfmv5/namelist.passivetrc is a file tracked by git, and it is
# overwritten with the one of BFM.
local bfm_nml_dir=$BFMDIR/build/tmp/OGS_PELAGIC
local out_dir=$OGSTMDIR/ready_for_model_namelists

echo "---------- Generating the namelists in $out_dir"
if [ ! -f "$bfm_nml_dir/namelist.passivetrc" ] ; then
   echo "ERROR: $bfm_nml_dir/namelist.passivetrc not found" >&2
   echo "       It is produced by the build of BFM: has BFM been built?" >&2
   exit 1
fi
if [ ! -f "$OGSTMDIR/bfmv5/ogstm_namelist_gen.py" ] ; then
   echo "ERROR: $OGSTMDIR/bfmv5/ogstm_namelist_gen.py not found" >&2
   exit 1
fi

mkdir -p "$out_dir" || exit 1
cp "$bfm_nml_dir/namelist.passivetrc" "$OGSTMDIR/bfmv5/" || exit 1
cd "$OGSTMDIR/bfmv5" || exit 1
# The script generates namelist.passivetrc_new: remove the one of a previous
# build, to be sure that it has been generated now
rm -f namelist.passivetrc_new
if is_chain_compilation ; then
   # Python of the conda environment of the chain; its bin directory is added
   # only for this command, since it contains also other tools (mpif90, ...)
   PATH=$OPA_HOME/HOST/$OPA_HOSTNAME/python_env/bin:$PATH ./ogstm_namelist_gen.py
else
   ./ogstm_namelist_gen.py
fi
if [ $? -ne 0 ] || [ ! -f namelist.passivetrc_new ] ; then
   echo "ERROR: ogstm_namelist_gen.py failed in $OGSTMDIR/bfmv5" >&2
   exit 1
fi

cp "$OGSTMDIR"/src/namelists/namelist* "$out_dir/" || exit 1
cp namelist.passivetrc_new "$out_dir/namelist.passivetrc" || exit 1 # overwriting
cp "$bfm_nml_dir"/*.nml "$out_dir/" || exit 1
}

generate_namelists

echo "---------- Build completed"
echo "ogstm executable: $CODE_DIR/$OGSTM_BLD_DIR/ogstm.xx"
echo "namelists:        $OGSTMDIR/ready_for_model_namelists"
