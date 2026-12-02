#!/bin/bash - 
#===============================================================================
set -o nounset                              # Treat unset variables as an error
#===============================================================================
#Purpose: 
#script to clean genome
ASSEMBLY=$1        #the fasta (can be the whole path in any folder)

./01_scripts/15_removeLowQual.sh "${ASSEMBLY}"
