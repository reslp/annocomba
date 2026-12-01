rule download_vipsania_models:
	output:
		ok = "databases/vipsania/downloaded.ok",
		versions = "databases/vipsania/models/versions.json"
	params:
		wd = os.getcwd(),
		model = config["abinitio"]["vipsania"]["model"]
	log:
		stdout = "databases/vipsania/DOWNLOAD-VIPSANIA.stdout.txt",
		stderr = "databases/vipsania/DOWNLOAD-VIPSANIA.stderr.txt"
	singularity: config["containers"]["vipsania"]
	shell:
		"""
		vipsania download {params.model} --dir databases/vipsania/models/ 1> {log.stdout} 2> {log.stderr}

		touch {output.ok}
		"""	

rule vipsania:
	input:
		assembly = rules.mask_repeats.output.soft,
		model = rules.download_vipsania_models.output.ok
	output:
		ok = "results/{sample}/VIPASANIA/vipsania.ok",
		gff = "results/{sample}/VIPASANIA/{sample}.vipsania."+config["abinitio"]["vipsania"]["model"]+".gff3",
		proteins = "results/{sample}/VIPASANIA/{sample}.vipsania."+config["abinitio"]["vipsania"]["model"]+".proteins.fasta",
		transcripts = "results/{sample}/VIPASANIA/{sample}.vipsania."+config["abinitio"]["vipsania"]["model"]+".transcripts.fasta"
	params:
		wd = os.getcwd(),
		model = config["abinitio"]["vipsania"]["model"]
	log:
		stdout = "results/{sample}/logs/VIPSANIA.stdout.txt",
		stderr = "results/{sample}/logs/VIPSANIA.stderr.txt"
	shadow: "minimal"
	singularity: config["containers"]["vipsania"]
	threads: config["threads"]["vipsania"]
	shell:
		"""
		#vipsania annotate {params.model} {input.assembly} \
		#-o {output.gff} --protein {output.proteins} --coding {output.transcripts} \
		#--model_dir {params.wd}/databases/vipsania/models --finetune --finetune_B 32 --progress_bar 1> {log.stdout} 2> {log.stdout}

		echo -e "## creating dummy output for vipsania" > {log.stdout}
		touch {log.stderr}

		touch {output.gff}
		touch {output.proteins}
		touch {output.transcripts}

		touch {output.ok}
		"""
rule tiberius:
	input:
		assembly = rules.mask_repeats.output.soft,
	output:
		ok = "results/{sample}/TIBERIUS/tiberius.ok",
		gff = "results/{sample}/TIBERIUS/{sample}.tiberius."+config["abinitio"]["tiberius"]["model"]+".gff3",
		proteins = "results/{sample}/TIBERIUS/{sample}.tiberius."+config["abinitio"]["tiberius"]["model"]+".proteins.fa",
		transcripts = "results/{sample}/TIBERIUS/{sample}.tiberius."+config["abinitio"]["tiberius"]["model"]+".transcripts.fa"
	params:
		wd = os.getcwd(),
		model = config["abinitio"]["tiberius"]["model"]
	log:
		stdout = "results/{sample}/logs/TIBERIUS.stdout.txt",
		stderr = "results/{sample}/logs/TIBERIUS.stderr.txt"
	shadow: "minimal"
	singularity: config["containers"]["tiberius"]
	threads: config["threads"]["tiberius"]
	shell:
		"""
		tiberius.py \
			--genome {input.assembly} \
        		--model_cfg {params.model} --threads {threads} \
        		--out {output.gff} --protseq results/{wildcards.sample}/TIBERIUS/{wildcards.sample}.tiberius.{params.model}.proteins.fa --codingseq results/{wildcards.sample}/TIBERIUS/{wildcards.sample}.tiberius.{params.model}.transcripts.fa 1> {log.stdout} 2> {log.stderr}

		touch {output.ok}
		"""
rule download_helixer_models:
	output:
		ok = "databases/helixer/downloaded.ok",
		models = directory("databases/helixer/models")
	params:
		wd = os.getcwd(),
		model = config["abinitio"]["helixer"]["model"]
	log:
		stdout = "databases/helixer/DOWNLOAD-HELIXER.stdout.txt",
		stderr = "databases/helixer/DOWNLOAD-HELIXER.stderr.txt"
	singularity: config["containers"]["helixer"]
	shell:
		"""
		mkdir databases/helixer/models/
		fetch_helixer_models.py -c databases/helixer/models/ 1> {log.stdout} 2> {log.stderr}

		touch {output.ok}
		"""	
rule helixer:
	input:
		assembly = rules.mask_repeats.output.soft,
		model = rules.download_helixer_models.output.ok
	output:
		ok = "results/{sample}/HELIXER/helixer.ok",
		gff = "results/{sample}/HELIXER/{sample}.helixer."+config["abinitio"]["helixer"]["model"]+".gff3"
	params:
		wd = os.getcwd(),
		model = config["abinitio"]["helixer"]["model"]
	log:
		stdout = "results/{sample}/logs/HELIXER.stdout.txt",
		stderr = "results/{sample}/logs/HELIXER.stderr.txt"
	shadow: "minimal"
	singularity: config["containers"]["helixer"]
	threads: config["threads"]["helixer"]
	shell:
		"""
		Helixer.py \
			--fasta-path {input.assembly} \
			--lineage {params.model} --downloaded-model-path {params.wd}/databases/helixer/models \
			--gff-output-path {output.gff} 1> {log.stdout} 2> {log.stderr}
		
		touch {output.ok}
		"""
