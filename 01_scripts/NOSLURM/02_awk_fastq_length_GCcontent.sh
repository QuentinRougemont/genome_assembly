#!/bin/bash - 
#===============================================================================
#set -o nounset                              # Treat unset variables as an error
#===============================================================================
#Purpose: 
#script to launch dorado in high accuracy mode
FASTQ=$1
GENOMESIZE=$2

./01_scripts/02_awk_fastq_length_GCcontent.sh "$FASTQ" "$GENOMESIZE" 
