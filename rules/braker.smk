include: "map_rnaseq.smk"

rule braker_protein:
	input:
		assembly = rules.mask_repeats.output.soft,
		protein_evidence = "results/{sample}/NR_PROTEIN_EVIDENCE/nr_external_proteins.cd-hit.fasta",
		gm_gtf = rules.genemark.output.gtf 
	output:
		ok = "results/{sample}/BRAKER-PROTEIN/braker.ok",
		gff = "results/{sample}/BRAKER-PROTEIN/braker.gff3",
		model = "results/{sample}/BRAKER-PROTEIN/species.tar.gz"
	params:
		wd = os.getcwd(),
		optional = config["braker"]["additional_params"],
		busco_lineage = config["busco_set"]
	log:
		"results/{sample}/logs/BRAKER-PROTEIN.log" 
	singularity: config["containers"]["braker"]
	threads: config["braker"]["threads"] 
	shell:
		"""
		cd results/{wildcards.sample}/BRAKER-PROTEIN

		# copy results from initial genemark run
		cp -rf $(dirname {params.wd}/{input.gm_gtf}) GeneMark-ES

		if [[ -d augustus ]]; then rm -rf augustus; fi
		mkdir augustus
		cp -r /opt/Augustus/config augustus/
		export AUGUSTUS_CONFIG_PATH={params.wd}/results/{wildcards.sample}/BRAKER-PROTEIN/augustus/config/

		{params.wd}/bin/BRAKER/scripts/braker.pl \
			--species={wildcards.sample} \
			--genome={params.wd}/{input.assembly} \
			--prot_seq={params.wd}/{input.protein_evidence} \
			--workingdir={params.wd}/results/{wildcards.sample}/BRAKER-PROTEIN \
			--skipGeneMark-ES --geneMarkGtf {params.wd}/{input.gm_gtf} \
			--AUGUSTUS_ab_initio --gff3 \
			--threads {threads} \
			--nocleanup \
			$(if [[ "{params.optional}" != "None" ]]; then echo -n "{params.optional}"; fi) 2>&1 | tee {params.wd}/{log} 

		echo -e "\n\n[$(date)]\tCleaning up:" >> {params.wd}/{log}
		tar cvfz species.tar.gz species
		find . -maxdepth 1 -name "aug_ab_initio*" -delete

		touch {params.wd}/{output.ok}
		"""

rule braker_prot_rna:
	input:
		assembly = rules.mask_repeats.output.soft,
		protein_evidence = "results/{sample}/NR_PROTEIN_EVIDENCE/nr_external_proteins.cd-hit.fasta",
		bam = rules.hisat2.output.bam
	output:
		ok = "results/{sample}/BRAKER-PROT-RNA/braker.ok",
		gff = "results/{sample}/BRAKER-PROT-RNA/braker.gff3",
		model = "results/{sample}/BRAKER-PROT-RNA/species.tar.gz"
	params:
		wd = os.getcwd(),
		optional = config["braker"]["additional_params"],
		busco_lineage = config["busco_set"],
		rnaseq_sets_dirs = get_rnaseq_dir,
		rnaseq_sets_ids = get_rnaseq_id
	log:
		"results/{sample}/logs/BRAKER-PROT-RNA.log" 
	singularity: config["containers"]["braker"]
	threads: config["braker"]["threads"] 
	shell:
		"""
		cd results/{wildcards.sample}/BRAKER-PROT-RNA

		if [[ -d augustus ]]; then rm -rf augustus; fi
		mkdir augustus
		cp -r /opt/Augustus/config augustus/
		export AUGUSTUS_CONFIG_PATH={params.wd}/results/{wildcards.sample}/BRAKER-PROT-RNA/augustus/config/

		echo -e "[$(date)]\tBRAKER will be executed in ETP mode (BRAKER3)." > {params.wd}/{log}
		echo -e "[$(date)]\tLog information is stored in file {params.wd}/results/{wildcards.sample}/BRAKER-PROT-RNA/braker.log" >> {params.wd}/{log}

		# to do - do RNAseq mapping with hisat2 beforehand and bring into braker via: --bam=rnaseq.bam

		{params.wd}/bin/BRAKER/scripts/braker.pl \
			--species={wildcards.sample} \
			--genome={params.wd}/{input.assembly} \
			--prot_seq={params.wd}/{input.protein_evidence} \
			--bam={params.wd}/{input.bam} \
			--workingdir={params.wd}/results/{wildcards.sample}/BRAKER-PROT-RNA \
			--AUGUSTUS_ab_initio --gff3 \
			--threads {threads} \
			--nocleanup \
			$(if [[ "{params.optional}" != "None" ]]; then echo -n "{params.optional}"; fi) 


		#clean up some
		echo -e "\n\n[$(date)]\tCleaning up:" >> {params.wd}/{log}
		tar cvfz species.tar.gz species
		find . -maxdepth 1 -name "aug_ab_initio*" -delete

		touch {params.wd}/{output.ok}
		"""

rule targz_braker_protein:
	input:
		{rules.braker_protein.output}
	output:
		"results/{sample}/BRAKER-PROTEIN/BRAKER-PROTEIN_targz.done"
	params:
		wd = os.getcwd(),
	log:
		"results/{sample}/logs/targz.BRAKER-PROTEIN.log" 
	shell:
		"""
		cd results/{wildcards.sample}/BRAKER-PROTEIN

		# archive all directories	
		for d in $(find ./ -maxdepth 1 -mindepth 1 -type d)
		do
			echo "compressing $d -> $d.tar.gz" >> {params.wd}/{log}
			{params.wd}/bin/archive.sh $d tar.gz
		done 
		
		mkdir temp_files
		mv $(find ./ -mindepth 1 -maxdepth 1 -type f | grep -v "braker." | grep -v "tar.gz$" | grep -v "tree.txt" | grep -v "content.txt" | grep -v "tar.gz.md5sum.txt") temp_files/
		{params.wd}/bin/archive.sh temp_files tar.gz

		touch {params.wd}/{output}
		"""

rule targz_braker_prot_rna:
	input:
		{rules.braker_prot_rna.output}
	output:
		"results/{sample}/BRAKER-PROT-RNA/BRAKER-PROT-RNA_targz.done"
	params:
		wd = os.getcwd(),
	log:
		"results/{sample}/logs/targz.BRAKER-PROT-RNA.log" 
	shell:
		"""
		cd results/{wildcards.sample}/BRAKER-PROT-RNA
		
		# archive all directories	
		for d in $(find ./ -maxdepth 1 -mindepth 1 -type d)
		do
			echo "compressing $d -> $d.tar.gz" >> {params.wd}/{log}
			{params.wd}/bin/archive.sh $d tar.gz
		done 
		
		mkdir temp_files
		mv $(find ./ -mindepth 1 -maxdepth 1 -type f | grep -v "braker." | grep -v "tar.gz$" | grep -v "tree.txt" | grep -v "content.txt" | grep -v "tar.gz.md5sum.txt") temp_files/
		{params.wd}/bin/archive.sh temp_files tar.gz

		touch {params.wd}/{output}
		"""
