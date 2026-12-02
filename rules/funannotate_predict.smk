include: "ab_initio_predictions.smk"

rule funannotate_predict_direct:
	input:
		assembly = rules.mask_repeats.output.soft,
		gm_gtf = rules.genemark.output.gtf,
		protein_evidence = "results/{sample}/NR_PROTEIN_EVIDENCE/nr_external_proteins.cd-hit.fasta",
		bam = trigger_hisat2,
		vipsania = trigger_vipsania,
		tiberius = trigger_tiberius,
		helixer = trigger_helixer
	output:
		check = "checkpoints/{sample}/FUNANNOTATE_predict-direct.done",
		proteins = "results/{sample}/FUNANNOTATE-direct/{sample}_preds/predict_results/{sample}.proteins.fa",
		gff = "results/{sample}/FUNANNOTATE-direct/{sample}_preds/predict_results/{sample}.gff3"
	params:
		folder = "{sample}",
		pred_folder = get_contig_prefix,
		sample_name = "{sample}",
		organism = config["predict"]["organism"],
		ploidy = config["predict"]["ploidy"],
		busco_db = config["funannotate_busco_set"],
		transcripts = get_transcripts_path,
		optional = config["predict"]["additional_params"],
		busco_seed_species = config["predict"]["busco_seed_species"],
		wd = os.getcwd()
	singularity:
		config["containers"]["funannotate"]
	log:
		"results/{sample}/logs/FUNANNOTATE_predict-direct.log"
	threads: config["predict"]["threads"] 
	shell:
		"""
		if [[ -d results/{params.folder}/FUNANNOTATE-direct ]]
		then
			rm -rf results/{params.folder}/FUNANNOTATE-direct
		fi
		mkdir results/{params.folder}/FUNANNOTATE-direct
		cd results/{params.folder}/FUNANNOTATE-direct
		export GENEMARK_PATH=/usr/local/Genemark
		export PATH=$PATH:/usr/local/SignalP

		## add some echos to know what is going on
		add_cmd=""
		if [[ -f "{params.transcripts[ests]}" ]]; then
			echo "[$(date)]\tTranscript evidence detected at {params.transcripts[ests]} - Will use in funannotate predict"
			add_cmd=$add_cmd" --transcript_evidence {params.transcripts[ests]}"
		else
			echo "[$(date)]\tNo transcript evidence detected."
		fi
		
		if [[ -f "{params.wd}/{input.bam}" ]]; then
			echo "[$(date)]\tRNA-seq data detected at  {params.wd}/{input.bam} - Will use in funannotate predict"
			add_cmd=$add_cmd" --rna_bam {params.wd}/{input.bam}"
		else
			echo "[$(date)]\tNo RNAseq data detected."
		fi
			

		if [[ -f "{params.wd}/{input.vipsania}" ]] || [[ -f "{params.wd}/{input.helixer}" ]] || [[ -f "{params.wd}/{input.tiberius}" ]]; then
			other_gff="--other_gff"
			mkdir other_predictions
			if [[ -f "{params.wd}/{input.vipsania}" ]]; then
				echo "[$(date)]\tVipsania predictions will be considered"
				other_gff=$other_gff" {params.wd}/{input.vipsania}:1"
			fi
			if [[ -f "{params.wd}/{input.helixer}" ]]; then
				echo "[$(date)]\tHelixer predictions will be considered"
				other_gff=$other_gff" {params.wd}/{input.helixer}:1"
			fi
			if [[ -f "{params.wd}/{input.tiberius}" ]]; then
				echo "[$(date)]\tTiberius predictions will be considered, but first I'll cleanup the gff file"
				filename=$(basename {params.wd}/{input.tiberius})
				python3 {params.wd}/bin/add_gene_wrappers.py {params.wd}/{input.tiberius} > other_predictions/$filename
				other_gff=$other_gff" $(pwd)/other_predictions/$filename:1"
			fi
		else
			other_gff=""
		fi

		if [[ "{params.optional}" != "None" ]]
		then
			add_cmd=$add_cmd" {params.optional}"
		fi

		funannotate predict -i {params.wd}/{input.assembly} -o {params.sample_name}_preds -s {params.sample_name} --name {params.pred_folder}_pred \
		--optimize_augustus --cpus {threads} --busco_db {params.busco_db} --organism {params.organism} --busco_seed_species {params.busco_seed_species} \
		--ploidy {params.ploidy} \
		--protein_evidence {params.wd}/data/funannotate_database/uniprot_sprot.fasta {params.wd}/results/{sample}/NR_PROTEIN_EVIDENCE/nr_external_proteins.cd-hit.fasta \
		--genemark_gtf {params.wd}/{input.gm_gtf} \
		$other_gff \
		$add_cmd 2>&1 | tee {params.wd}/{log}

		##
		touch {params.wd}/{output.check}

		""" 

rule funannotate_predict_post_maker:
	input:
		assembly = rules.mask_repeats.output.soft,
		gm_gtf = rules.genemark.output.gtf,
		bam = trigger_hisat2,
		vipsania = trigger_vipsania,
		tiberius = trigger_tiberius,
		helixer = trigger_helixer,
		maker_pass2 = "checkpoints/{sample}/merge_MAKER_PASS2.ok"
	output:
		check = "checkpoints/{sample}/FUNANNOTATE_predict-post_maker.done",
		proteins = "results/{sample}/FUNANNOTATE-post_maker/{sample}_preds/predict_results/{sample}.gff3"
	params:
		folder = "{sample}",
		pred_folder = get_contig_prefix,
		sample_name = "{sample}",
		organism = config["predict"]["organism"],
		ploidy = config["predict"]["ploidy"],
		busco_db = config["funannotate_busco_set"],
		maker_weight= config["predict"]["maker_weight"],
		transcripts = get_transcripts_path,
		optional = config["predict"]["additional_params"],
		wd = os.getcwd()
	singularity:
		config["containers"]["funannotate"]
	log:
		"results/{sample}/logs/FUNANNOTATE_predict-post_maker.log"
	threads: config["predict"]["threads"] 
	shell:
		"""
		if [[ -d results/{params.folder}/FUNANNOTATE-post_maker ]]
		then
			rm -rf results/{params.folder}/FUNANNOTATE-post_maker
		fi
		mkdir results/{params.folder}/FUNANNOTATE-post_maker
		export GENEMARK_PATH=/usr/local/Genemark
		export PATH=$PATH:/usr/local/SignalP

		cd results/{params.folder}/FUNANNOTATE-post_maker

		if [ -d /data/database/trained_species/maker_{wildcards.sample} ]; then rm -rf /data/database/trained_species/maker_{wildcards.sample}; fi
		mkdir -p /data/database/trained_species/maker_{wildcards.sample}/augustus
		{params.wd}/bin/initiate_trained_species.sh maker {wildcards.sample} > /data/database/trained_species/maker_{wildcards.sample}/info.json

		#it's important that the directory has 'config' at it's base - funannotate expects that
		mkdir -p AUGUSTUS/config
		#copy from the original AUGUSTUS_CONFIG_PATH in the container
		cp -rf $AUGUSTUS_CONFIG_PATH/* AUGUSTUS/config/
		export AUGUSTUS_CONFIG_PATH=$(pwd)/AUGUSTUS/config/
		#these are the parameters after MAKER
		mkdir -p AUGUSTUS/config/species/maker_{wildcards.sample}
		cp {params.wd}/results/{params.folder}/AUGUSTUS.PASS2/training_params/* AUGUSTUS/config/species/maker_{wildcards.sample}/
		
		cd $AUGUSTUS_CONFIG_PATH/species/maker_{wildcards.sample}
		base=$(ls *_weightmatrix.txt | sed 's/_weightmatrix.txt//')
		echo -e "renaming all files"
		for f in $(ls -1 ); do mv $f $(echo $f | sed "s/^$base/maker_{params.folder}/"); done
		for f in $(ls -1 *parameters.cfg*); do echo -e "fixing $f - replacing '$base' with 'maker_{params.folder}'"; sed -i "s/$base/maker_{params.folder}/g" $f; done
		cd -
		cp -pv $AUGUSTUS_CONFIG_PATH/species/maker_{wildcards.sample}/* /data/database/trained_species/maker_{wildcards.sample}/augustus/


		# gather gff files from previous ab initio predictions
		if [[ -f "{params.wd}/{input.vipsania}" ]] || [[ -f "{params.wd}/{input.helixer}" ]] || [[ -f "{params.wd}/{input.tiberius}" ]]; then
			other_gff="--other_gff"
			mkdir other_predictions
			if [[ -f "{params.wd}/{input.vipsania}" ]]; then
				echo "[$(date)]\tVipsania predictions will be considered"
				other_gff=$other_gff" {params.wd}/{input.vipsania}:1"
			fi
			if [[ -f "{params.wd}/{input.helixer}" ]]; then
				echo "[$(date)]\tHelixer predictions will be considered"
				other_gff=$other_gff" {params.wd}/{input.helixer}:1"
			fi
			if [[ -f "{params.wd}/{input.tiberius}" ]]; then
				echo "[$(date)]\tTiberius predictions will be considered, but first I'll cleanup the gff file"
				filename=$(basename {params.wd}/{input.tiberius})
				python3 {params.wd}/bin/add_gene_wrappers.py {params.wd}/{input.tiberius} > other_predictions/$filename
				other_gff=$other_gff" $(pwd)/other_predictions/$filename:1"
			fi
			if [[ -f "{params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff" ]]; then
				echo "[$(date)]\tMAKER annotation {params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff (weight: {params.maker_weight}) will be used in funannotate predict"
				other_gff=$other_gff" {params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff:{params.maker_weight}"
			fi
		else
			other_gff=""
		fi

		## add some echos to know what is going on
		add_cmd=""
		if [[ -f "{params.transcripts[ests]}" ]]; then
			echo "Transcript evidence detected at {params.transcripts[ests]} - Will use in funannotate predict"
			add_cmd=$add_cmd" --transcript_evidence {params.transcripts[ests]}"
		else
			echo "No transcript evidence detected."
		fi
		if [[ -f "{params.wd}/{input.bam}" ]]; then
			echo "[$(date)]\tRNA-seq data detected at  {params.wd}/{input.bam} - Will use in funannotate predict"
			add_cmd=$add_cmd" --rna_bam {params.wd}/{input.bam}"
		else
			echo "[$(date)]\tNo RNAseq data detected."
		fi
			
		if [[ "{params.optional}" != "None" ]]
		then
			add_cmd=$add_cmd" {params.optional}"
		fi

		funannotate predict -i {params.wd}/{input.assembly} -o {params.sample_name}_preds -s {params.sample_name} --name {params.pred_folder}_pred \
		--optimize_augustus --cpus {threads} --busco_db {params.busco_db} --organism {params.organism} --busco_seed_species maker_{params.folder} \
		--ploidy {params.ploidy} \
		--protein_evidence {params.wd}/data/funannotate_database/uniprot_sprot.fasta {params.wd}/results/{sample}/NR_PROTEIN_EVIDENCE/nr_external_proteins.cd-hit.fasta \
		--genemark_gtf {params.wd}/{input.gm_gtf} \
		$other_gff \
		$add_cmd 2>&1 | tee {params.wd}/{log}

		##
		touch {params.wd}/{output.check}

		""" 

rule funannotate_predict_post_braker:
	input:
		assembly = rules.mask_repeats.output.soft,
		gm_gtf = rules.genemark.output.gtf, # needs to choose as well. if braker protein get from braker, else get from genemark as usual
		bam = trigger_hisat2,
		braker_protrna = fetch_funannotate_post_braker_protrna,
		braker_protein = fetch_funannotate_post_braker_protein,
		vipsania = trigger_vipsania,
		tiberius = trigger_tiberius,
		helixer = trigger_helixer
	output:
		check = "checkpoints/{sample}/FUNANNOTATE_predict-post_braker.done",
		proteins = "results/{sample}/FUNANNOTATE-post_braker/{sample}_preds/predict_results/{sample}.gff3"
	params:
		folder = "{sample}",
		pred_folder = get_contig_prefix,
		sample_name = "{sample}",
		organism = config["predict"]["organism"],
		ploidy = config["predict"]["ploidy"],
		busco_db = config["funannotate_busco_set"],
		braker_weight= config["predict"]["braker_weight"],
		transcripts = get_transcripts_path,
		optional = config["predict"]["additional_params"],
		wd = os.getcwd()
	singularity:
		config["containers"]["funannotate"]
	log:
		"results/{sample}/logs/FUNANNOTATE_predict-post_braker.log"
	threads: config["predict"]["threads"] 
	shell:
		"""
		if [[ -d results/{params.folder}/FUNANNOTATE-post_braker ]]
		then
			rm -rf results/{params.folder}/FUNANNOTATE-post_braker
		fi
		mkdir results/{params.folder}/FUNANNOTATE-post_braker
		export GENEMARK_PATH=/usr/local/Genemark
		export PATH=$PATH:/usr/local/SignalP

		cd results/{params.folder}/FUNANNOTATE-post_braker

		if [ -d /data/database/trained_species/braker_{wildcards.sample} ]; then rm -rf /data/database/trained_species/braker_{wildcards.sample}; fi
		mkdir -p /data/database/trained_species/braker_{wildcards.sample}/augustus
		{params.wd}/bin/initiate_trained_species.sh braker {wildcards.sample} > /data/database/trained_species/braker_{wildcards.sample}/info.json

		#it's important that the directory has 'config' at it's base - funannotate expects that
		mkdir -p AUGUSTUS/config
		#copy from the original AUGUSTUS_CONFIG_PATH in the container
		cp -rf $AUGUSTUS_CONFIG_PATH/* AUGUSTUS/config/
		export AUGUSTUS_CONFIG_PATH=$(pwd)/AUGUSTUS/config/


		# this is specific to braker - we want to get the models from previous runs that were the most accurate
		echo -ne "" > accuracies.txt
		if [[ -f "{params.wd}/{input.braker_protein}" ]]; then
			accuracy=$(grep "The accuracy after training" {params.wd}/results/Sparicotyle_chrysophrii/BRAKER-PROTEIN/braker.log | perl -ne 'chomp; @a=split(" "); print "$a[-1]"')
			echo -e "protein\\t$accuracy" >> accuracies.txt
		fi
		if [[ -f "{params.wd}/{input.braker_protrna}" ]]; then
			accuracy=$(grep "The accuracy after training" {params.wd}/results/Sparicotyle_chrysophrii/BRAKER-PROT-RNA/braker.log | perl -ne 'chomp; @a=split(" "); print "$a[-1]"')
  			echo -e "protrna\\t$accuracy" >> accuracies.txt
		fi
		winner=$(sort -n -k 2 accuracies.txt | tail -n 1 | cut -f 1)
		if [[ "$winner" == "protein" ]]; then
			echo -e "Using pretrained Augustus models from previous BRAKER protein run with accuracy $(grep "protein" accuracies.txt | cut -f 2)"
			tar xfz {params.wd}/results/{params.sample_name}/BRAKER-PROTEIN/species.tar.gz -C $AUGUSTUS_CONFIG_PATH/
		elif [[ "$winner" == "protrna" ]]; then
			echo -e "Using pretrained Augustus models from previous BRAKER RNA+PROTEIN run with accuracy $(grep "protrna" accuracies.txt | cut -f 2)"
			tar xfz {params.wd}/results/{params.sample_name}/BRAKER-PROT-RNA/species.tar.gz -C $AUGUSTUS_CONFIG_PATH/
		fi

		cd $AUGUSTUS_CONFIG_PATH/species/{wildcards.sample}
		echo -e "renaming all files"
		for f in $(ls -1 {wildcards.sample}_*); do mv $f $(echo $f | sed "s/^{wildcards.sample}/braker_{wildcards.sample}/"); done
		for f in $(ls -1 *parameters.cfg*); do echo -e "fixing $f - replacing '{wildcards.sample}' with 'braker_{wildcards.sample}'"; sed -i "s/{wildcards.sample}/braker_{wildcards.sample}/g" $f; done
		cd -
		mv $AUGUSTUS_CONFIG_PATH/species/{wildcards.sample} $AUGUSTUS_CONFIG_PATH/species/braker_{wildcards.sample}
		cp -pv $AUGUSTUS_CONFIG_PATH/species/braker_{wildcards.sample}/* /data/database/trained_species/braker_{wildcards.sample}/augustus/

		## add some echos to know what is going on
		other_gff="--other_gff"
		mkdir other_predictions
		if [[ -f "{params.wd}/{input.braker_protein}" ]]; then
			echo "BRAKER GFF detected at {params.wd}/{input.braker_protein} - Will use in funannotate predict"
			other_gff=$other_gff" {params.wd}/{input.braker_protein}:{params.braker_weight}"
		fi
		if [[ -f "{params.wd}/{input.braker_protrna}" ]]; then
			echo "BRAKER GFF detected at {params.wd}/{input.braker_protrna} - Will use in funannotate predict"
			other_gff=$other_gff" {params.wd}/{input.braker_protrna}:{params.braker_weight}"
		fi
		if [[ -f "{params.wd}/{input.vipsania}" ]]; then
			echo "[$(date)]\tVipsania predictions will be considered"
			other_gff=$other_gff" {params.wd}/{input.vipsania}:1"
		fi
		if [[ -f "{params.wd}/{input.helixer}" ]]; then
			echo "[$(date)]\tHelixer predictions will be considered"
			other_gff=$other_gff" {params.wd}/{input.helixer}:1"
		fi
		if [[ -f "{params.wd}/{input.tiberius}" ]]; then
			echo "[$(date)]\tTiberius predictions will be considered, but first I'll cleanup the gff file"
			filename=$(basename {params.wd}/{input.tiberius})
			python3 {params.wd}/bin/add_gene_wrappers.py {params.wd}/{input.tiberius} > other_predictions/$filename
			other_gff=$other_gff" $(pwd)/other_predictions/$filename:1"
		fi
		add_cmd=""
		if [[ -f "{params.transcripts[ests]}" ]]; then
			echo "Transcript evidence detected at {params.transcripts[ests]} - Will use in funannotate predict"
			add_cmd=$add_cmd" --transcript_evidence {params.transcripts[ests]}"
		else
			echo "No transcript evidence detected."
		fi
		if [[ -f "{params.wd}/{input.bam}" ]]; then
			echo "[$(date)]\tRNA-seq data detected at  {params.wd}/{input.bam} - Will use in funannotate predict"
			add_cmd=$add_cmd" --rna_bam {params.wd}/{input.bam}"
		else
			echo "[$(date)]\tNo RNAseq data detected."
		fi
		if [[ "{params.optional}" != "None" ]]
		then
			add_cmd=$add_cmd" {params.optional}"
		fi

		funannotate predict -i {params.wd}/{input.assembly} -o {params.sample_name}_preds -s {params.sample_name} --name {params.pred_folder}_pred \
		--optimize_augustus --cpus {threads} --busco_db {params.busco_db} --organism {params.organism} --busco_seed_species braker_{params.folder} \
		--ploidy {params.ploidy} \
		--protein_alignments {params.wd}/results/{params.sample_name}/FUNANNOTATE-direct/{params.sample_name}_preds/predict_misc/protein_alignments.gff3 \
		--genemark_gtf {params.wd}/{input.gm_gtf} \
		$other_gff \
		$add_cmd 2>&1 | tee {params.wd}/{log}

		##
		touch {params.wd}/{output.check}

		""" 
rule funannotate_predict_post_funannotate:
	input:
		assembly = rules.mask_repeats.output.soft,
		gm_gtf = rules.genemark.output.gtf, # needs to choose as well. if braker protein get from braker, else get from genemark as usual
		bam = trigger_hisat2,
		funannotate = fetch_funannotate_post_funannotate,
		vipsania = trigger_vipsania,
		tiberius = trigger_tiberius,
		helixer = trigger_helixer
	output:
		check = "checkpoints/{sample}/FUNANNOTATE_predict-post_funannotate.done",
		proteins = "results/{sample}/FUNANNOTATE-post_funannotate/{sample}_preds/predict_results/{sample}.gff3"
	params:
		folder = "{sample}",
		pred_folder = get_contig_prefix,
		sample_name = "{sample}",
		organism = config["predict"]["organism"],
		ploidy = config["predict"]["ploidy"],
		busco_db = config["funannotate_busco_set"],
		funannotate_weight= config["predict"]["funannotate_weight"],
		transcripts = get_transcripts_path,
		optional = config["predict"]["additional_params"],
		wd = os.getcwd()
	singularity:
		config["containers"]["funannotate"]
	log:
		"results/{sample}/logs/FUNANNOTATE_predict-post_funannotate.log"
	threads: config["predict"]["threads"] 
	shell:
		"""
		if [[ -d results/{params.folder}/FUNANNOTATE-post_funannotate ]]
		then
			rm -rf results/{params.folder}/FUNANNOTATE-post_funannotate
		fi
		mkdir results/{params.folder}/FUNANNOTATE-post_funannotate
		export GENEMARK_PATH=/usr/local/Genemark
		export PATH=$PATH:/usr/local/SignalP

		cd results/{params.folder}/FUNANNOTATE-post_funannotate

		if [ -d /data/database/trained_species/funannotate_{wildcards.sample} ]; then rm -rf /data/database/trained_species/funannotate_{wildcards.sample}; fi
		mkdir -p /data/database/trained_species/funannotate_{wildcards.sample}/augustus
		{params.wd}/bin/initiate_trained_species.sh funannotate {wildcards.sample} > /data/database/trained_species/funannotate_{wildcards.sample}/info.json

		#it's important that the directory has 'config' at it's base - funannotate expects that
		mkdir -p AUGUSTUS/config
		#copy from the original AUGUSTUS_CONFIG_PATH in the container
		cp -rf $AUGUSTUS_CONFIG_PATH/* AUGUSTUS/config/
		export AUGUSTUS_CONFIG_PATH=$(pwd)/AUGUSTUS/config/


		# this is specific to post-funannotate - we want to get the models from the previous run
		lowercase_sample=$(echo "{wildcards.sample}" | tr '[:upper:]' '[:lower:]')
		cp -rpf {params.wd}/results/{wildcards.sample}/FUNANNOTATE-direct/{wildcards.sample}_preds/predict_misc/ab_initio_parameters/augustus/species/$lowercase_sample $AUGUSTUS_CONFIG_PATH/species/funannotate_{wildcards.sample}

		cd $AUGUSTUS_CONFIG_PATH/species/funannotate_{wildcards.sample}
		echo -e "renaming all files"
		for f in $(ls -1 $lowercase_sample\_*); do mv $f $(echo $f | sed "s/^$lowercase_sample/funannotate_{wildcards.sample}/"); done
		for f in $(ls -1 *parameters.cfg*); do echo -e "fixing $f - replacing '$lowercase_sample' with 'funannoate_{wildcards.sample}'"; sed -i "s/$lowercase_sample/funannoate_{wildcards.sample}/g" $f; done
		cd -
		cp -pv $AUGUSTUS_CONFIG_PATH/species/funannotate_{wildcards.sample}/* /data/database/trained_species/funannotate_{wildcards.sample}/augustus/

		## add some echos to know what is going on
		other_gff="--other_gff"
		mkdir other_predictions
		if [[ -f "{params.wd}/{input.funannotate}" ]]; then
			echo "FUNANNOTATE GFF detected at {params.wd}/{input.funannotate} - Will use in funannotate predict, but first, cleaning up tRNAs"
			python3 {params.wd}/bin/clean_gff_tRNA.py {params.wd}/{input.funannotate} > other_predictions/{wildcards.sample}.funannotate.clean.gff3
			other_gff=$other_gff" $(pwd)/other_predictions/{wildcards.sample}.funannotate.clean.gff3:{params.funannotate_weight}"
		fi
		if [[ -f "{params.wd}/{input.vipsania}" ]]; then
			echo "[$(date)]\tVipsania predictions will be considered"
			other_gff=$other_gff" {params.wd}/{input.vipsania}:1"
		fi
		if [[ -f "{params.wd}/{input.helixer}" ]]; then
			echo "[$(date)]\tHelixer predictions will be considered"
			other_gff=$other_gff" {params.wd}/{input.helixer}:1"
		fi
		if [[ -f "{params.wd}/{input.tiberius}" ]]; then
			echo "[$(date)]\tTiberius predictions will be considered, but first I'll cleanup the gff file"
			filename=$(basename {params.wd}/{input.tiberius})
			python3 {params.wd}/bin/add_gene_wrappers.py {params.wd}/{input.tiberius} > other_predictions/$filename
			other_gff=$other_gff" $(pwd)/other_predictions/$filename:1"
		fi
		add_cmd=""
		if [[ -f "{params.transcripts[ests]}" ]]; then
			echo "Transcript evidence detected at {params.transcripts[ests]} - Will use in funannotate predict"
			add_cmd=$add_cmd" --transcript_evidence {params.transcripts[ests]}"
		else
			echo "No transcript evidence detected."
		fi
		if [[ -f "{params.wd}/{input.bam}" ]]; then
			echo "[$(date)]\tRNA-seq data detected at  {params.wd}/{input.bam} - Will use in funannotate predict"
			add_cmd=$add_cmd" --rna_bam {params.wd}/{input.bam}"
		else
			echo "[$(date)]\tNo RNAseq data detected."
		fi
		if [[ "{params.optional}" != "None" ]]
		then
			add_cmd=$add_cmd" {params.optional}"
		fi

		funannotate predict -i {params.wd}/{input.assembly} -o {params.sample_name}_preds -s {params.sample_name} --name {params.pred_folder}_pred \
		--optimize_augustus --cpus {threads} --busco_db {params.busco_db} --organism {params.organism} --busco_seed_species braker_{params.folder} \
		--ploidy {params.ploidy} \
		--protein_alignments {params.wd}/results/{params.sample_name}/FUNANNOTATE-direct/{params.sample_name}_preds/predict_misc/protein_alignments.gff3 \
		--genemark_gtf {params.wd}/{input.gm_gtf} \
		$other_gff \
		$add_cmd 2>&1 | tee {params.wd}/{log}

		##
		touch {params.wd}/{output.check}

		""" 
rule funannotate_predict_post_all:
	input:
		assembly = rules.mask_repeats.output.soft,
		gm_gtf = rules.genemark.output.gtf, # needs to choose as well. if braker protein get from braker, else get from genemark as usual
		bam = trigger_hisat2,
		funannotate = fetch_funannotate_post_funannotate,
		braker_protrna = fetch_funannotate_post_braker_protrna,
		braker_protein = fetch_funannotate_post_braker_protein,
		vipsania = trigger_vipsania,
		tiberius = trigger_tiberius,
		helixer = trigger_helixer,
		maker = "checkpoints/{sample}/merge_MAKER_PASS2.ok"
	output:
		check = "checkpoints/{sample}/FUNANNOTATE_predict-post_all.done",
		proteins = "results/{sample}/FUNANNOTATE-post_all/{sample}_preds/predict_results/{sample}.gff3"
	params:
		folder = "{sample}",
		pred_folder = get_contig_prefix,
		sample_name = "{sample}",
		organism = config["predict"]["organism"],
		ploidy = config["predict"]["ploidy"],
		busco_db = config["funannotate_busco_set"],
		maker_weight= config["predict"]["maker_weight"],
		braker_weight= config["predict"]["braker_weight"],
		funannotate_weight= config["predict"]["funannotate_weight"],
		transcripts = get_transcripts_path,
		optional = config["predict"]["additional_params"],
		wd = os.getcwd()
	singularity:
		config["containers"]["funannotate"]
	log:
		"results/{sample}/logs/FUNANNOTATE_predict-post_all.log"
	threads: config["predict"]["threads"] 
	shell:
		"""
		if [[ -d results/{params.folder}/FUNANNOTATE-post_all ]]
		then
			rm -rf results/{params.folder}/FUNANNOTATE-post_all
		fi
		mkdir results/{params.folder}/FUNANNOTATE-post_all
		export GENEMARK_PATH=/usr/local/Genemark
		export PATH=$PATH:/usr/local/SignalP

		cd results/{params.folder}/FUNANNOTATE-post_all

		if [ -d /data/database/trained_species/all_{wildcards.sample} ]; then rm -rf /data/database/trained_species/all_{wildcards.sample}; fi
		mkdir -p /data/database/trained_species/all_{wildcards.sample}/augustus
		{params.wd}/bin/initiate_trained_species.sh all {wildcards.sample} > /data/database/trained_species/all_{wildcards.sample}/info.json

		#it's important that the directory has 'config' at it's base - funannotate expects that
		mkdir -p AUGUSTUS/config
		#copy from the original AUGUSTUS_CONFIG_PATH in the container
		cp -rf $AUGUSTUS_CONFIG_PATH/* AUGUSTUS/config/
		export AUGUSTUS_CONFIG_PATH=$(pwd)/AUGUSTUS/config/

		# we want to get the models from previous runs that were the most accurate
		echo -ne "" > accuracies.txt
		# this is specific to braker
		if [[ -f "{params.wd}/{input.braker_protein}" ]]; then
			accuracy=$(grep "The accuracy after training" {params.wd}/results/Sparicotyle_chrysophrii/BRAKER-PROTEIN/braker.log | perl -ne 'chomp; @a=split(" "); print "$a[-1]"')
			echo -e "protein\\t$accuracy" >> accuracies.txt
		fi
		if [[ -f "{params.wd}/{input.braker_protrna}" ]]; then
			accuracy=$(grep "The accuracy after training" {params.wd}/results/Sparicotyle_chrysophrii/BRAKER-PROT-RNA/braker.log | perl -ne 'chomp; @a=split(" "); print "$a[-1]"')
  			echo -e "protrna\\t$accuracy" >> accuracies.txt
		fi
		# this adds the accuracy parameters from the Maker-augustus runs
		if [[ -f "{params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff" ]]; then
			cat {params.wd}/results/Sparicotyle_chrysophrii/AUGUSTUS.PASS2/summary.tsv >> accuracies.txt
		fi
		# this part decides which model had highest accuracy
		winner=$(sort -n -k 2 accuracies.txt | tail -n 1 | cut -f 1)
		if [[ "$winner" == 0* ]]; then
			# if one of the augustus-maker trained models is the best it starts with '0' (aed cutoff) - this is the MAKER route
			echo -e "Using pretrained Augustus models from previous MAKER run (aed cutoff: $winner) with accuracy $(grep "^$winner" accuracies.txt | cut -f 2)"
			mkdir -p AUGUSTUS/config/species/all_{wildcards.sample}
			cp {params.wd}/results/{params.folder}/AUGUSTUS.PASS2/training_params/* AUGUSTUS/config/species/all_{wildcards.sample}/
			
			cd $AUGUSTUS_CONFIG_PATH/species/all_{wildcards.sample}
			base=$(ls *_weightmatrix.txt | sed 's/_weightmatrix.txt//')
			echo -e "renaming all files"
			for f in $(ls -1 ); do mv $f $(echo $f | sed "s/^$base/all_{params.folder}/"); done
			for f in $(ls -1 *parameters.cfg*); do echo -e "fixing $f - replacing '$base' with 'all_{params.folder}'"; sed -i "s/$base/all_{params.folder}/g" $f; done
			cd -
			cp -pv $AUGUSTUS_CONFIG_PATH/species/all_{wildcards.sample}/* /data/database/trained_species/all_{wildcards.sample}/augustus/
		else	
			if [[ "$winner" == "protein" ]]; then
				echo -e "Using pretrained Augustus models from previous BRAKER protein run with accuracy $(grep "protein" accuracies.txt | cut -f 2)"
				tar xfz {params.wd}/results/{params.sample_name}/BRAKER-PROTEIN/species.tar.gz -C $AUGUSTUS_CONFIG_PATH/
			elif [[ "$winner" == "protrna" ]]; then
				echo -e "Using pretrained Augustus models from previous BRAKER RNA+PROTEIN run with accuracy $(grep "protrna" accuracies.txt | cut -f 2)"
				tar xfz {params.wd}/results/{params.sample_name}/BRAKER-PROT-RNA/species.tar.gz -C $AUGUSTUS_CONFIG_PATH/
			fi
			cd $AUGUSTUS_CONFIG_PATH/species/{wildcards.sample}
			echo -e "renaming all files"
			for f in $(ls -1 {wildcards.sample}_*); do mv $f $(echo $f | sed "s/^{wildcards.sample}/all_{wildcards.sample}/"); done
			for f in $(ls -1 *parameters.cfg*); do echo -e "fixing $f - replacing '{wildcards.sample}' with 'all_{wildcards.sample}'"; sed -i "s/{wildcards.sample}/all_{wildcards.sample}/g" $f; done
			cd -
			mv $AUGUSTUS_CONFIG_PATH/species/{wildcards.sample} $AUGUSTUS_CONFIG_PATH/species/all_{wildcards.sample}
			cp -pv $AUGUSTUS_CONFIG_PATH/species/all_{wildcards.sample}/* /data/database/trained_species/all_{wildcards.sample}/augustus/
		fi

		## add some echos to know what is going on
		other_gff="--other_gff"
		mkdir other_predictions
		if [[ -f "{params.wd}/{input.funannotate}" ]]; then
			echo "FUNANNOTATE GFF detected at {params.wd}/{input.funannotate} - Will use in funannotate predict, but first, cleaning up tRNAs"
			python3 {params.wd}/bin/clean_gff_tRNA.py {params.wd}/{input.funannotate} > other_predictions/{wildcards.sample}.funannotate.clean.gff3
			other_gff=$other_gff" $(pwd)/other_predictions/{wildcards.sample}.funannotate.clean.gff3:{params.funannotate_weight}"
		fi
		if [[ -f "{params.wd}/{input.braker_protein}" ]]; then
			echo "BRAKER GFF detected at {params.wd}/{input.braker_protein} - Will use in funannotate predict"
			other_gff=$other_gff" {params.wd}/{input.braker_protein}:{params.braker_weight}"
		fi
		if [[ -f "{params.wd}/{input.braker_protrna}" ]]; then
			echo "BRAKER GFF detected at {params.wd}/{input.braker_protrna} - Will use in funannotate predict"
			other_gff=$other_gff" {params.wd}/{input.braker_protrna}:{params.braker_weight}"
		fi
		if [[ -f "{params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff" ]]; then
			echo "MAKER GFF detected at {params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff - Will use in funannotate predict"
			other_gff=$other_gff" {params.wd}/results/{params.sample_name}/MAKER.PASS2/{params.sample_name}.all.maker.gff:{params.braker_weight}"
		fi
		if [[ -f "{params.wd}/{input.vipsania}" ]]; then
			echo "[$(date)]\tVipsania predictions will be considered"
			other_gff=$other_gff" {params.wd}/{input.vipsania}:1"
		fi
		if [[ -f "{params.wd}/{input.helixer}" ]]; then
			echo "[$(date)]\tHelixer predictions will be considered"
			other_gff=$other_gff" {params.wd}/{input.helixer}:1"
		fi
		if [[ -f "{params.wd}/{input.tiberius}" ]]; then
			echo "[$(date)]\tTiberius predictions will be considered, but first I'll cleanup the gff file"
			filename=$(basename {params.wd}/{input.tiberius})
			python3 {params.wd}/bin/add_gene_wrappers.py {params.wd}/{input.tiberius} > other_predictions/$filename
			other_gff=$other_gff" $(pwd)/other_predictions/$filename:1"
		fi
		add_cmd=""
		if [[ -f "{params.transcripts[ests]}" ]]; then
			echo "Transcript evidence detected at {params.transcripts[ests]} - Will use in funannotate predict"
			add_cmd=$add_cmd" --transcript_evidence {params.transcripts[ests]}"
		else
			echo "No transcript evidence detected."
		fi
		if [[ -f "{params.wd}/{input.bam}" ]]; then
			echo "[$(date)]\tRNA-seq data detected at  {params.wd}/{input.bam} - Will use in funannotate predict"
			add_cmd=$add_cmd" --rna_bam {params.wd}/{input.bam}"
		else
			echo "[$(date)]\tNo RNAseq data detected."
		fi
		if [[ "{params.optional}" != "None" ]]
		then
			add_cmd=$add_cmd" {params.optional}"
		fi

		funannotate predict -i {params.wd}/{input.assembly} -o {params.sample_name}_preds -s {params.sample_name} --name {params.pred_folder}_pred \
		--optimize_augustus --cpus {threads} --busco_db {params.busco_db} --organism {params.organism} --busco_seed_species all_braker_{params.folder} \
		--ploidy {params.ploidy} \
		--protein_evidence {params.wd}/data/funannotate_database/uniprot_sprot.fasta {params.wd}/results/{sample}/NR_PROTEIN_EVIDENCE/nr_external_proteins.cd-hit.fasta \
		$other_gff \
		--genemark_gtf {params.wd}/{input.gm_gtf} $add_cmd 2>&1 | tee {params.wd}/{log}

		##
		touch {params.wd}/{output.check}

		""" 

rule tarpredict_direct:
	input:
		{rules.funannotate_predict_direct.output}
	output:
		"checkpoints/{sample}/FUNANNOTATE_tarpredict-direct.done"
	params:
		pred_folder = get_contig_prefix,
		folder = "{sample}"
	shell:
		"""
		cd results/{params.folder}/FUNANNOTATE-direct/{params.folder}_preds/predict_misc
		echo -e "Archiving $(pwd)/EVM -> $(pwd)/EVM.tar"
		tar -cf EVM.tar EVM && rm -r EVM
		echo -e "Archiving $(pwd)/busco -> $(pwd)/busco.tar"
		tar -cf busco.tar busco && rm -r busco
		echo -e "Archiving $(pwd)/busco_proteins -> $(pwd)/busco_proteins.tar"
		tar -cf busco_proteins.tar busco_proteins && rm -r busco_proteins
		touch ../../../../../{output}
		"""		

rule tarpredict_post_maker:
	input:
		{rules.funannotate_predict_post_maker.output}
	output:
		"checkpoints/{sample}/FUNANNOTATE_tarpredict-post_maker.done"
	params:
		pred_folder = get_contig_prefix,
		folder = "{sample}"
	shell:
		"""
		cd results/{params.folder}/FUNANNOTATE-post_maker/{params.folder}_preds/predict_misc
		echo -e "Archiving $(pwd)/EVM -> $(pwd)/EVM.tar"
		tar -cf EVM.tar EVM && rm -r EVM
		echo -e "Archiving $(pwd)/busco -> $(pwd)/busco.tar"
		tar -cf busco.tar busco && rm -r busco
		echo -e "Archiving $(pwd)/busco_proteins -> $(pwd)/busco_proteins.tar"
		tar -cf busco_proteins.tar busco_proteins && rm -r busco_proteins
		touch ../../../../../{output}
		"""		

rule tarpredict_post_braker:
	input:
		{rules.funannotate_predict_post_braker.output}
	output:
		"checkpoints/{sample}/FUNANNOTATE_tarpredict-post_braker.done"
	params:
		pred_folder = get_contig_prefix,
		folder = "{sample}"
	shell:
		"""
		cd results/{params.folder}/FUNANNOTATE-post_braker/{params.folder}_preds/predict_misc
		echo -e "Archiving $(pwd)/EVM -> $(pwd)/EVM.tar"
		tar -cf EVM.tar EVM && rm -r EVM
		echo -e "Archiving $(pwd)/busco -> $(pwd)/busco.tar"
		tar -cf busco.tar busco && rm -r busco
		echo -e "Archiving $(pwd)/busco_proteins -> $(pwd)/busco_proteins.tar"
		tar -cf busco_proteins.tar busco_proteins && rm -r busco_proteins
		touch ../../../../../{output}
		"""		

rule tarpredict_post_funannotate:
	input:
		{rules.funannotate_predict_post_funannotate.output}
	output:
		"checkpoints/{sample}/FUNANNOTATE_tarpredict-post_funannotate.done"
	params:
		pred_folder = get_contig_prefix,
		folder = "{sample}"
	shell:
		"""
		cd results/{params.folder}/FUNANNOTATE-post_funannotate/{params.folder}_preds/predict_misc
		echo -e "Archiving $(pwd)/EVM -> $(pwd)/EVM.tar"
		tar -cf EVM.tar EVM && rm -r EVM
		echo -e "Archiving $(pwd)/busco -> $(pwd)/busco.tar"
		tar -cf busco.tar busco && rm -r busco
		echo -e "Archiving $(pwd)/busco_proteins -> $(pwd)/busco_proteins.tar"
		tar -cf busco_proteins.tar busco_proteins && rm -r busco_proteins
		touch ../../../../../{output}
		"""

rule tarpredict_post_all:
	input:
		{rules.funannotate_predict_post_all.output}
	output:
		"checkpoints/{sample}/FUNANNOTATE_tarpredict-post_all.done"
	params:
		pred_folder = get_contig_prefix,
		folder = "{sample}"
	shell:
		"""
		cd results/{params.folder}/FUNANNOTATE-post_all/{params.folder}_preds/predict_misc
		echo -e "Archiving $(pwd)/EVM -> $(pwd)/EVM.tar"
		tar -cf EVM.tar EVM && rm -r EVM
		echo -e "Archiving $(pwd)/busco -> $(pwd)/busco.tar"
		tar -cf busco.tar busco && rm -r busco
		echo -e "Archiving $(pwd)/busco_proteins -> $(pwd)/busco_proteins.tar"
		tar -cf busco_proteins.tar busco_proteins && rm -r busco_proteins
		touch ../../../../../{output}
		"""		
#rule aggregate_funannotate_predict:
#	input:
#		expand("checkpoints/{name}/FUNANNOTATE_tarpredict.done", name=get_sample_selection())
#	output:
#		"checkpoints/{sample}/aggregate_funannotate_predict.done"
#	shell:
#		"""
#		touch {output}
#		"""	
