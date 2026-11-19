#! /bin/bash

# is_chain_compilation and the other functions shared with the builder
source "$(dirname "${BASH_SOURCE[0]}")/chain_utils.sh"

 OGSTM_RELEASE=release-4.7
 BFM_RELEASE=ogs_release-5.5.0
 VAR3D_RELEASE=release-4.2
 OASIM_RELEASE=release-1.1

# Where the repositories are cloned: the HOST directory of the chain when the
# build is part of an OPA chain, the current working directory otherwise
if is_chain_compilation ; then
   DOWNLOAD_TARGET=$OPA_HOME/HOST/$OPA_HOSTNAME
else
   DOWNLOAD_TARGET=$PWD
fi
echo "DOWNLOAD_TARGET= $DOWNLOAD_TARGET"

# ----------- BFM library ---------------------

cd $DOWNLOAD_TARGET

# Requirement: to have an account on git server
git clone git@github.com:CMCC-Foundation/BiogeochemicalFluxModel.git bfm
cd bfm
git checkout -b $BFM_RELEASE $BFM_RELEASE

cd $DOWNLOAD_TARGET
git clone git@github.com:inogs/ogstm.git
cd ogstm
git checkout -b $OGSTM_RELEASE $OGSTM_RELEASE

cd $DOWNLOAD_TARGET
git clone git@github.com:BIOPTIMOD/Forward_Adjoint.git
cd Forward_Adjoint
git checkout -b $OASIM_RELEASE $OASIM_RELEASE

cd $DOWNLOAD_TARGET
git clone git@github.com:BIOPTIMOD/OASIM_ATM.git OASIM
cd OASIM
git checkout -b $OASIM_RELEASE $OASIM_RELEASE

cd $DOWNLOAD_TARGET
git clone git@github.com:inogs/3dVarBio.git 3DVar
cd 3DVar
git checkout -b $VAR3D_RELEASE $VAR3D_RELEASE


