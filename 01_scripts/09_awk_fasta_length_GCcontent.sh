#!/bin/bash
#===============================================================================
#          FILE: 09_awk_fasta_length.sh
#         USAGE: ./09_awk_fasta_length.sh <$fasta(.gz)> <SPECIES> 
#   DESCRIPTION: computing and plotting length of final contig and GC% 
#       OPTIONS: 3 arguments : 1) the fasta file 
#                              2) a specie name or any custom ID 
#  REQUIREMENTS: awk
#          BUGS: ---
#         NOTES: ---
#        AUTHOR: Q. Rougemont 
#  ORGANIZATION: 
#       CREATED: 30/11/2024 11:54:40
#      REVISION: 04/12/2026 10:02:20
#===============================================================================
set -o nounset                              # Treat unset variables as an error
#===============================================================================
fasta=$1   #full path to the fasta.(gz)
SPECIES=$2 #species/Strain/whatever genome_id (eg: hpippopotame001) 

OUTFOLDER=09_length_distrib/"$SPECIES"
mkdir -p "$OUTFOLDER"/ 2>/dev/null

if [ ! -s "$OUTFOLDER"/"$SPECIES".len.gc.gz ] 
then
    #output not found run the code:
    #check file  
    if file --mime-type "$fasta" | grep -q gzip$; then
       echo "$fasta is gzipped"
        zcat "$fasta" \
           | awk -F"\t" '{
              if(NR%2==1) 
                  {printf(">%s\t",substr($0,2));} 
              else if(NR%2==0) print length "\t" gsub(/[GC]/, "")
              }' |\
           awk -F"\t" '{print $0"\t"$3/$2}'  \
           |gzip > "$OUTFOLDER"/"$SPECIES".len.gc.gz
     else
        echo "$fasta is not gzipped"
        awk -F"\t" '{
              if(NR%2==1) 
                  {printf(">%s\t",substr($0,2));} 
              else if(NR%2==0) print length "\t" gsub(/[GC]/, "")
              }' "$fasta" |\
           awk -F"\t" '{print $0"\t"$3/$2}'  \
           |gzip > "$OUTFOLDER"/"$SPECIES".len.gc.gz
     fi

else
    echo -e "\n------------\ngc and len info already available\n------------\n\n"
fi
Rscript 01_scripts/Rscripts/plot_len_gc.R  "$OUTFOLDER"/"$SPECIES".len.gc.gz
