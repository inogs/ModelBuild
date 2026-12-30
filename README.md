# ModelBuild

Scripts to download and compile the **ogstm** biogeochemical model, coupled
with **BFM** and with its companion libraries (Forward_Adjoint, OASIM and 3DVar).

The installation is made of two steps, each done by its own script:

1. **Download** — `downloader_ogstm_bfm.sh` clones the source code of all the
   components, at the releases fixed in the script.
2. **Build** — `builder_ogstm_bfm.sh` compiles the components in the right
   order and produces the `ogstm.xx` executable and the namelists for the model.

Both scripts work in two modes:

- **standalone**: the default, for a build on any machine;
- **OPA chain**: used automatically when the build is part of an OPA chain
  installation, that is when `OPA_HOME` and `OPA_HOSTNAME` are defined and the
  scripts lie inside `$OPA_HOME/HOST/$OPA_HOSTNAME`. In this mode the
  configuration and the environment (compilers, libraries) come from the chain.
  If you are reading this guide, probably you don't need to care about this
  mode (unless you are trying to understand how the
  [opa_chain_builder](https://github.com/inogs/opa_chain_builder) works).

The shared logic of the two scripts is in `chain_utils.sh`, which is not meant
to be run directly.


## Contents of the repository

| File | Purpose |
|---|---|
| `downloader_ogstm_bfm.sh` | Step 1: clones the source code of the components |
| `builder_ogstm_bfm.sh` | Step 2: compiles the components |
| `builder_config.inc` | Configuration of the build in standalone mode (compiler, debug, OpenMP, modules, 3DVar) |
| `chain_utils.sh` | Functions shared by the two scripts (detection of the OPA chain mode, paths) |
| `machines/` | Environment files for specific machines (paths of the libraries), to be selected in `builder_config.inc` |


## Requirements

### Access to the source code

The components are cloned from GitHub through SSH, so you need a GitHub account
with an SSH key registered on it and read access to the repositories listed in
the [next section](#step-1-download). Check the access with:

```bash
ssh -T git@github.com
```

which must answer `Hi <username>! You've successfully authenticated ...`.

If your key is kept in an SSH agent, make sure that the agent is available in
the shell where you run the downloader (on some machines the agent is set up
only in login shells).

### Compilers and libraries

The build needs:

- Fortran and C compilers with MPI wrappers (`mpif90`, `mpicc` for GNU;
  `mpiifort`/`mpiifx`, `mpiicc`/`mpiicx` for Intel);
- netCDF-C and netCDF-Fortran;
- PnetCDF, with its Fortran interface;
- PETSc, built with the same MPI;
- cmake (at least 3.18) and GNU make;
- python3 (only the standard library), for the generation of the namelists.

The paths of the libraries are given to the build through the variables
`NETCDF_INC`, `NETCDF_LIB`, `NETCDFF_INC`, `NETCDFF_LIB`, `PNETCDF_INC`,
`PNETCDF_LIB`, `PETSC_INC` and `PETSC_LIB`. They are set by an environment
file, chosen in section 3 of `builder_config.inc`: one of the files in
`machines/` of this repository, or one of the module files in
`ogstm/compilers/machine_modules/` for the HPC clusters.

#### Ubuntu 26.04

All the requirements are available as Ubuntu packages:

```bash
sudo apt install build-essential gfortran cmake pkg-config \
                 openmpi-bin libopenmpi-dev \
                 libnetcdf-dev libnetcdff-dev libpnetcdf-dev petsc-dev
```

The matching environment file is `machines/ubuntu26`, to be used with
`OGSTM_COMPILER=gfortran`. Its paths are written explicitly, since on Ubuntu
`pkg-config` and `nf-config` report wrong library directories for PnetCDF and
netCDF-Fortran, and the Fortran module of PnetCDF (`pnetcdf.mod`) is not in
`/usr/include` but in `/usr/lib/x86_64-linux-gnu/fortran/gfortran-mod-16`.


## Step 1: download

### Syntax

```
downloader_ogstm_bfm.sh [ DOWNLOAD_DIR ]
downloader_ogstm_bfm.sh -h | --help
```

The script can be launched from any directory. The codes are cloned in:

- `DOWNLOAD_DIR`, if given. It is created if it does not exist; a relative
  path is taken with respect to the current directory;
- otherwise, `$OPA_HOME/HOST/$OPA_HOSTNAME` when the build is part of an OPA
  chain;
- otherwise, the current directory.

The script prints the chosen directory as `DOWNLOAD_TARGET= ...`.

### Example

```bash
~/ModelBuild/downloader_ogstm_bfm.sh ~/MODEL_CODE
```

### What is downloaded

| Directory | Repository | Release |
|---|---|---|
| `bfm` | `git@github.com:CMCC-Foundation/BiogeochemicalFluxModel.git` | `ogs_release-5.5.0` |
| `ogstm` | `git@github.com:inogs/ogstm.git` | `release-4.7` |
| `Forward_Adjoint` | `git@github.com:BIOPTIMOD/Forward_Adjoint.git` | `release-1.1` |
| `OASIM` | `git@github.com:BIOPTIMOD/OASIM_ATM.git` | `release-1.1` |
| `3DVar` | `git@github.com:inogs/3dVarBio.git` | `release-4.2` |

The releases are set by the variables at the top of `downloader_ogstm_bfm.sh`
(`BFM_RELEASE`, `OGSTM_RELEASE`, `OASIM_RELEASE` — used for both
Forward_Adjoint and OASIM — and `VAR3D_RELEASE`). In each repository a local
branch is created with the same name as the release tag.

These directories must not already exist (or must be empty) in the download
directory: `git clone` refuses to clone into a non-empty directory.

After the download, and before the build, you can customise:

- `bfm/build/configurations/OGS_PELAGIC/layout`, for the variables of BFM;
- `ogstm/bfmv5/BFMtab.xml`, for the output frequency of ogstm.


## Step 2: build

### Syntax

```
builder_ogstm_bfm.sh [ CODE_DIR ]
builder_ogstm_bfm.sh -h | --help
```

`CODE_DIR` is the directory where the codes have been downloaded, the one
containing `bfm`, `ogstm`, `Forward_Adjoint`, `OASIM` and `3DVar`. The script
can be launched from any directory, and `CODE_DIR` is chosen with the same
logic of the downloader:

- `CODE_DIR`, if given (it must exist; a relative path is taken with respect
  to the current directory);
- otherwise, `$OPA_HOME/HOST/$OPA_HOSTNAME` when the build is part of an OPA
  chain;
- otherwise, the current directory.

So, if the same argument (or the same working directory) is used for both
scripts, the builder finds the codes cloned by the downloader. The script
prints the chosen directory as `CODE_DIR= ...`.

`builder_config.inc` is read after moving into `CODE_DIR`: paths relative to
the working directory in it (such as the module file in `ogstm/`) are relative
to `CODE_DIR`.

### Example

```bash
~/ModelBuild/builder_ogstm_bfm.sh ~/MODEL_CODE
```

### Configuration

In standalone mode the build is configured by `builder_config.inc`, in this
repository. Its four sections set:

| Section | Variables | Meaning |
|---|---|---|
| 1. Compiler | `OGSTM_ARCH`, `OGSTM_OS`, `OGSTM_COMPILER`, `DEBUG` | Choose the compiler (`gfortran` or `intel`) and production (`DEBUG=`) or debug (`DEBUG=.dbg`) flags |
| 2. OpenMP | `OPENMP_FLAG` | `-fopenmp` to enable OpenMP in BFM, Forward_Adjoint and 3DVar; empty (the default) to disable it |
| 3. Environment | `MODULEFILE` | The environment file that loads the modules and/or sets the paths of the libraries (see [Compilers and libraries](#compilers-and-libraries)); only one `export MODULEFILE=` line must be active; the chosen file is sourced at the end of the section |
| 4. 3DVar | `OCEANVAR`, `DEBUG_OCEANVAR` | `OCEANVAR=true` builds 3DVar and links ogstm with the data assimilation (and with PETSc and PnetCDF); `DEBUG_OCEANVAR` is the `DEBUG` of 3DVar |

The default configuration is the one for the CINECA G100 cluster, with the
Intel compilers. For example, on Ubuntu 26.04 with the GNU compilers:

```bash
# Section 1
# OGSTM_COMPILER=intel
OGSTM_COMPILER=gfortran

# Section 3
# export MODULEFILE=$PWD/ogstm/compilers/machine_modules/g100.intel
export MODULEFILE=$(modelbuild_dir)/machines/ubuntu26
```

The compiler flags of BFM, Forward_Adjoint and 3DVar are in the files
`OGSTM_ARCH.OGSTM_OS.OGSTM_COMPILER[DEBUG].inc` of each component (for example
`x86_64.LINUX.gfortran.inc`); those of ogstm and OASIM are in their cmake files,
and they are chosen from the compiler and from `DEBUG`. If a file is missing,
the builder stops and lists the available ones.

### What the builder does

The components are built in this order, each one with the libraries of the
previous ones:

| Component | How it is built | Compiler flags from | Output |
|---|---|---|---|
| 3DVar (only if `OCEANVAR=true`) | `gmake`, with `compiler.inc` | `3DVar/<arch>.inc` (with `DEBUG_OCEANVAR`) | `3DVar/libvar_3d.a` and modules |
| BFM | `bfm/build/bfm_configure.sh`, configuration `OGS_PELAGIC` | `bfm/compilers/<arch>.inc` | `bfm/lib/libbfm.a`, `bfm/include/` |
| Forward_Adjoint | `make`, with `src/compiler.inc` | `Forward_Adjoint/src/<arch>.inc` | `Forward_Adjoint/lib/libadj.a`, `Forward_Adjoint/include/` |
| OASIM | cmake, through `OASIM/build_<release\|debug>_<gcc\|intel>.sh` | cmake files of OASIM | `OASIM/builds/<version>_<compiler>/OASIMlib/liboasim.so` |
| ogstm | cmake, with `DataAssimilation.cmake` (if `OCEANVAR=true`) or `GeneralCmake.cmake`, copied to `ogstm/CMakeLists.txt` | the same cmake file | `CODE_DIR/OGSTM_BUILD/ogstm.xx` |
| namelists | `ogstm/bfmv5/ogstm_namelist_gen.py` | — | `ogstm/ready_for_model_namelists/` |

After each step the builder checks that the expected files have really been
produced. If something fails, it stops with a message starting with `ERROR:`,
that tells what is missing and where it has been searched for; the log of
`bfm_configure.sh` is in `bfm/build/Logs/`.

### Outputs

At the end the builder prints:

```
---------- Build completed
ogstm executable: CODE_DIR/OGSTM_BUILD/ogstm.xx
namelists:        CODE_DIR/ogstm/ready_for_model_namelists
```

With `DEBUG=.dbg` the build directory of ogstm is `CODE_DIR/OGSTM_BUILD_DBG`.

### Notes

- **Rebuilding.** The builder can be launched again on the same `CODE_DIR`:
  BFM is always regenerated and recompiled from scratch, while the other
  components recompile only what has changed. cmake remembers the configuration
  of the previous build: after changing the compiler, remove
  `CODE_DIR/OGSTM_BUILD` (or `OGSTM_BUILD_DBG`) first.
- **Files tracked by git that the build modifies.** The builder writes the
  `ARCH` line of `bfm/build/configurations/OGS_PELAGIC/configuration`,
  `bfm_configure.sh` regenerates some sources of BFM, and the namelist
  generation overwrites `ogstm/bfmv5/namelist.passivetrc` with the one of BFM.
  These changes are expected: do not commit them by mistake.
- **Do not move `CODE_DIR` after the build.** `liboasim.so` is a shared library
  and its path is written in `ogstm.xx`: if the codes are moved, build them again.
- **OASIM with GNU** is compiled with `-march=native`: the executable is
  optimised for the CPU of the machine where it is built, and it may not run on
  a different one.

### Known issues

The fixes needed by the GNU compilers are not yet in all the releases
downloaded by the downloader: until they are, a GNU build from a fresh download
fails in two components.

- **BFM** (`ogs_release-5.5.0`): in `bfm/compilers/x86_64.LINUX.gfortran.inc`,
  replace `--free-line-length-160` with `-ffree-line-length-none` (some lines are
  longer than 160 characters) and add `$(OPENMP_FLAG)` to `FC` and `LD`.
- **ogstm** (`release-4.7`): the fixes are on the branch
  `compile_using_gfortran` of `inogs/ogstm`; check it out in `CODE_DIR/ogstm`
  before the build.

The Intel builds are not affected.


## Using the model

The builder produces:

- the executable, `CODE_DIR/OGSTM_BUILD/ogstm.xx`;
- the namelists, in `CODE_DIR/ogstm/ready_for_model_namelists/`: those of ogstm
  (`src/namelists/`), the `*.nml` of BFM and `namelist.passivetrc`, generated
  from the variables of BFM.

ogstm is run in parallel with the MPI launcher of the same MPI used for the
build (for example `mpirun` of OpenMPI), from a directory containing the
namelists and the input data of the model.
