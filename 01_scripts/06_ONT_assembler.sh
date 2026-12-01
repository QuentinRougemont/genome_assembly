#!/bin/bash
#===============================================================================
#          FILE: 06_ONT_assembler.sh
# 
#         USAGE: ./06_ONT_assembler.sh <genome> <genomesize> <nanotype> <assembler> <database> <buscotype>
# 
#   DESCRIPTION: script to run flye/canu/shasta for ONT data + run busco
# 
#       OPTIONS: 
#  REQUIREMENTS: fastq.gz input
#          BUGS: ---
#         NOTES: ---
#        AUTHOR: Q. Rougemont + Alexandra Jalaber Dupont de Dinechin
#  ORGANIZATION: 
#       CREATED: 07/08/2024 11:54:40
#      REVISION:  ---
#===============================================================================
# Check if the number of arguments is correct
if [ $# -lt 6  ]; then
    echo "USAGE: $0 : <FASTQ> <OUTFOLDER> <genomesize> <nanotype> <assembler> <database> <buscotype>"
    echo -e "Expecting five arguments : \n 
    \t 1: <FASTQ>    : genome (fastq.gz) \n
    \t 2: <OUTFOLDER> : folder for the results \n 
      \t 3: <genomesize> : estimated genome size \n
      \t 4: <nanotype>  : ONT technology: nano-hq or nano-raw
      \t 5: <assembler>: type assembler : canu flye shasta raven\n
      \t 6: <database>: For Busco\n
      \t 7: <buscotype>: gene predictor for Busco : augustus metaeuk miniprot"
    exit 1
else
    FASTQ=$1
    OUTFOLDER=$2
    genomesize=$3
    nanotype=$4
    assembler=$5
    database=$6
    buscotype=$7
fi
source cpu_mem
source config
#===============================================================================
echo -e "\n\nrunning ONT genome assembly"
echo "INFOLDER is $INFOLDER"
echo "OUTFOLDER is $OUTFOLDER"
echo "genome size is $genomesize"
echo "nanotype is $nanotype"
echo "assembler is $assembler"
echo "database is $database"
echo -e "buscotype is $buscotype\n\n"
#===============================================================================
# Run different assemblers based on the provided assembler argument
if [[ "${assembler,,}" == "flye" ]]; then
    if [ ! -s "${OUTFOLDER}"/assembly.fasta ]; then
        # Run flye with the full path to input files
        if [[ "${nanotype}" == "nano-raw" ]] ; then
            echo "run flye on nano-raw: "
            flye --nano-raw "$FASTQ" \
                 --genome-size "$genomesize" \
                 -o "${OUTFOLDER}" \
                 -t "$NCPUS_FLYE"
        elif [[ "${nanotype}" == 'nano-hq' ]] ; then
            echo "assuming nano-hq"
            flye --nano-hq  "$FASTQ" \
                --genome-size "$genomesize" \
                -o "${OUTFOLDER}" \
                -t "$NCPUS_FLYE"
        else
            echo 
            "error unknown sequencing type"
            exit
        fi
    else
        echo The file "${OUTFOLDER}"/assembly.fasta already exist
    fi 
    #declare assembly for later:
    assembly="${OUTFOLDER}"/assembly.fasta

elif [[ "${assembler,,}" == "hifiasm" ]];then
    for fasta in "${OUTFOLDER}"/*.fasta
    do
        if [ ! -e "$fasta"  ]; then
            if [ "$ploidy" == "1" ] ; then
                hifiasm -o "${OUTFOLDER}"/"$SPECIES" \
                    --primary \
                    --ont \
                    -t32 \
                    "$FASTQ"
                awk '/^S/{print ">"$2;print $3}' "${OUTFOLDER}"/"${SPECIES}".p_ctg.gfa \
                    > "${OUTFOLDER}"/"${SPECIES}".p_ctg.fasta
    	        assembly="${OUTFOLDER}"/"${SPECIES}".p_ctg.fasta 

            elif [ "$ploidy" == "2" ] ; then
                hifiasm -o "${OUTFOLDER}"/"$SPECIES" \
                    --ont \
                    -t32 \
                    "$FASTQ"
                awk '/^S/{print ">"$2;print $3}' "${OUTFOLDER}"/"${SPECIES}".bp.hap1.p_ctg.gfa \
                    > "${OUTFOLDER}"/"${SPECIES}".hap1.fasta
                awk '/^S/{print ">"$2;print $3}' "${OUTFOLDER}"/"${SPECIES}".bp.hap2.p_ctg.gfa \
                    > "${OUTFOLDER}"/"${SPECIES}".hap2.fasta

               #we will only consider the hap1 for basic stats:
    	       assembly="${OUTFOLDER}"/"${SPECIES}".hap1.fasta 
    	       assembly2="${OUTFOLDER}"/"${SPECIES}".hap2.fasta 

            fi
        else
            echo The file "${OUTFOLDER}"/assembly.*.fasta already exist
        fi
    done
elif [[ "${assembler,,}" == "canu" ]];then
    for fasta in "${OUTFOLDER}"/assembly.contigs.fasta
    do
        if [ ! -e "$fasta"  ]; then
            # Run Canu with the genome size
            canu -p assembly \
                -d "${OUTFOLDER}" \
                genomeSize="${genomesize}" \
                minReadLength=1200 \
               -nanopore "$FASTQ"
        else
            echo The file "${OUTFOLDER}"/assembly.*.fasta already exist
        fi 
    done

    assembly="${OUTFOLDER}"/assembly.contigs.fasta

elif [[ "${assembler,,}" == "shasta" ]];then
    
    if [ ! -f "${OUTFOLDER}"/Assembly.fasta  ]; then
        # Run Shasta with the config Nanopore-May2022
        shasta --input TMP/input.fq.gz \
            --assemblyDirectory \
            "${OUTFOLDER}" \
            --config Nanopore-May2022 \
            --thread "$NCPUS_FLYE"

    else
        echo -e "The file $OUTFOLDER/Assembly.fasta already exist"
    fi 

    assembly="${OUTFOLDER}"/Assembly.fasta

elif [[ "${assembler,,}" == "raven" ]];then
    if [ ! -f "${OUTFOLDER}"/assembly.fasta  ]; then
        raven -t "$NCPUS_FLYE" \
            "$INFOLDER" > "$OUTFOLDER"/assembly.fasta
     
        # Run BUSCO with different options based on the provided busco type argument
        busco -c "$NCPUS_BUSCO" --out_path "${OUTFOLDER}"/ \
                -i "${OUTFOLDER}"/Assembly.fasta  \
                -l "$database" \
                -m genome -f \
                "$genefinder"
    else
        echo The file "${OUTFOLDER}"/assembly.fasta already exist
    fi
    assembly="${OUTFOLDER}"/assembly.fasta
fi
#run awk to get length 
awk '/^>/ {if (seqlen){print seqlen}
     printf(">%s\t",substr($0,2)) ;seqlen=0;next;} 
    { seqlen += length($0)}END{print seqlen}' "$assembly"  > assembly_length.txt  
    

#===============================================================================
echo -e "\n-------------------------------"
echo -e "\trunning quast                  " 
echo -e "\n-------------------------------"
if [ ! -s "${OUTFOLDER}"/quast/report.pdf ]
then
    quast.py --threads 4 --eukaryote -o "${OUTFOLDER}"/quast "$assembly" 
else
    echo -e "\n-------------------------------"
    echo "quast already ok"
    echo -e "\n-------------------------------"
fi
if [ "$ploidy" == 2 ] ; then
    quast.py --threads 4 --eukaryote -o "${OUTFOLDER}"/quast "$assembly2" 
 fi    
##===============================================================================
#compleasm.py download "${database}"
#
#if [ ! -s "${OUTFOLDER}"/compleasm/summary.txt ]
#then
#    #run
#    compleasm.py run -t "$NCPUS_COMPLEASM" \
#            -l "${database}" \
#            -a "${assembly}" \
#            -o "${OUTFOLDER}"/compleasm
#else
#    echo -e "\n-------------------------------"
#    echo "compleasm already ok "
#    echo -e "\n-------------------------------"
#fi
#
##===============================================================================
#===============================================================================
eval "$(conda shell.bash hook)"
conda activate busco6.1.0

# Run BUSCO with different options based on the provided busco type argument
echo -e "\n-------------\nrunning busco\n-------------\n"
#make command for busco gene finder:
genefinder=$(echo "--""$buscotype" )

#running busco:
for file in "${OUTFOLDER}"/BUSCO_*/short*txt  
do
    if [ ! -s "${file}" ] 
    then
        busco -c "$NCPUS_BUSCO" \
            --out_path "${OUTFOLDER}"/ \
            -i "${assembly}" \
            -l "${database}" \
            -m genome \
            -f \
            --skip_bbtools \
            "$genefinder"
    else
        echo "busco already ok"
    fi
done 
if [ "$ploidy" == 2 ] ; then
    for file in "${OUTFOLDER}"/BUSCO_*/short*txt  
    do
        if [ ! -s "${file}" ] 
        then
            busco -c "$NCPUS_BUSCO" \
                --out_path "${OUTFOLDER}"/ \
                -i "${assembly2}" \
                -l "${database}" \
                -m genome \
               --skip_bbtools \
               -f \
                "$genefinder"
    else
        echo "busco already ok"
    fi
    done 
fi

