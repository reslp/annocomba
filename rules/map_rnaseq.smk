rule hisat2:
	input:
		assembly = rules.mask_repeats.output.soft,
	output:
		ok = "results/{sample}/RNAseq_mapping/hisat2.ok",
		bam = "results/{sample}/RNAseq_mapping/{sample}.bam"
	params:
		wd = os.getcwd(),
		rnaseq_sets_dirs = get_rnaseq_dir,
		rnaseq_sets_ids = get_rnaseq_id
	log:
		stdout = "results/{sample}/logs/RNAseq_mapping.stdout.txt",
		stderr = "results/{sample}/logs/RNAseq_mapping.stderr.txt"
	shadow: "minimal"
	singularity: config["containers"]["braker"]
	threads: config["threads"]["hisat2"]
	shell:
		"""

		echo -e "[$(date)]\tIndexing the genome of {wildcards.sample}." 1> {log.stdout}
		hisat2-build -p {threads} {params.wd}/{input.assembly} genome 1>> {log.stdout} 2> {log.stderr}

		echo -e "[$(date)]\tMapping RNA-Seq reads to the genome of {wildcards.sample}." 1>> {log.stdout}
		hisat2 -x genome -1 {params.wd}/{params.rnaseq_sets_dirs}/{params.rnaseq_sets_ids}_1.fastq.gz -2 {params.wd}/{params.rnaseq_sets_dirs}/{params.rnaseq_sets_ids}_2.fastq.gz --dta -p {threads} -S {wildcards.sample}.sam 1>> {log.stdout} 2>> {log.stderr}

		echo -e "[$(date)]\tConverting SAM file into a sorted BAM file for {wildcards.sample} -> {params.wd}/{output.bam}." 1>> {log.stdout}
		/usr/bin//samtools sort -o {output.bam} -@ {threads} {wildcards.sample}.sam 1>> {log.stdout} 2>> {log.stderr}


		touch {output.ok}
		"""

rule bam2hints:
	input:
		bam = rules.hisat2.output.bam
	output:
		ok = "results/{sample}/RNAseq_mapping/bam2hints.ok",
		gff = "results/{sample}/RNAseq_mapping/{sample}.hints_bam.gff"
	params:
		wd = os.getcwd(),
	log:
		stdout = "results/{sample}/logs/RNAseq_bam2hints.stdout.txt",
		stderr = "results/{sample}/logs/RNAseq_bam2hints.stderr.txt"
	shadow: "minimal"
	singularity: config["containers"]["funannotate"]
	shell:
		"""
		bam2hints --intronsonly --in {input.bam} --out={output.gff} 1> {log.stdout} 2> {log.stderr}
		
		touch {output.ok}
		"""
