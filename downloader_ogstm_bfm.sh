#! /bin/bash

# is_chain_compilation and the other functions shared with the builder
source "$(dirname "${BASH_SOURCE[0]}")/chain_utils.sh"

 OGSTM_RELEASE=release-4.7
 BFM_RELEASE=ogs_release-5.5.0
 VAR3D_RELEASE=release-4.2
 OASIM_RELEASE=release-1.1

usage() {
echo "SYNOPSIS"
echo "Download the codes of ogstm, BFM, Forward_Adjoint, OASIM and 3DVar"
echo "downloader_ogstm_bfm.sh [ DOWNLOAD_DIR ]"
echo ""
echo " DOWNLOAD_DIR is created if it does not exist. Without it, the codes are"
echo " cloned in the HOST directory of the chain (\$OPA_HOME/HOST/\$OPA_HOSTNAME)"
echo " when the build is part of an OPA chain, in the current directory otherwise."
echo "EXAMPLE"
echo " ./downloader_ogstm_bfm.sh \$HOME/MODEL_CODE"
}

if [ $# -gt 1 ] ; then
   usage
   exit 1
fi
if [ "$1" == -h ] || [ "$1" == --help ] ; then
   usage
   exit 0
fi

# Where the repositories are cloned: the directory given as argument, if any;
# otherwise the HOST directory of the chain when the build is part of an OPA
# chain, the current working directory in the other cases
if [ $# -eq 1 ] ; then
   mkdir -p "$1" || exit 1
   # absolute path, since the script moves among directories
   DOWNLOAD_TARGET=$(cd "$1" && pwd) || exit 1
elif is_chain_compilation ; then
   DOWNLOAD_TARGET=$OPA_HOME/HOST/$OPA_HOSTNAME
else
   DOWNLOAD_TARGET=$PWD
fi
echo "DOWNLOAD_TARGET= $DOWNLOAD_TARGET"

# ----------- BFM library ---------------------

cd "$DOWNLOAD_TARGET" || exit 1

# Requirement: to have an account on git server
git clone git@github.com:CMCC-Foundation/BiogeochemicalFluxModel.git bfm
cd bfm || exit 1
git checkout -b $BFM_RELEASE $BFM_RELEASE

cd "$DOWNLOAD_TARGET" || exit 1
git clone git@github.com:inogs/ogstm.git
cd ogstm || exit 1
git checkout -b $OGSTM_RELEASE $OGSTM_RELEASE

cd "$DOWNLOAD_TARGET" || exit 1
git clone git@github.com:BIOPTIMOD/Forward_Adjoint.git
cd Forward_Adjoint || exit 1
git checkout -b $OASIM_RELEASE $OASIM_RELEASE

cd "$DOWNLOAD_TARGET" || exit 1
git clone git@github.com:BIOPTIMOD/OASIM_ATM.git OASIM
cd OASIM || exit 1
git checkout -b $OASIM_RELEASE $OASIM_RELEASE

cd "$DOWNLOAD_TARGET" || exit 1
git clone git@github.com:inogs/3dVarBio.git 3DVar
cd 3DVar || exit 1
git checkout -b $VAR3D_RELEASE $VAR3D_RELEASE
