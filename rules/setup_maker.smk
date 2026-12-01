
rule setup_augustus:
	output: 
		augustus_ok = "bin/augustus/augustus.ok"
	singularity:
		config["containers"]["augustus"]
	shell:
		"""
		#extract all augustus scripts from container
		cp -rf /usr/share/augustus bin/
		#replace autoAug.pl with local version
		cp bin/autoAug.pl bin/augustus/scripts/
		touch {output.augustus_ok}
		"""
rule setup_maker:
	input:
		maker_tarball = config["maker_tarball"],
		augustus = rules.setup_augustus.output.augustus_ok
	params:
		repbase = config["RepbaseRepeatMaskerEdition"]
	singularity:
		config["containers"]["premaker"]
	output: 
		bin = directory("bin/maker/bin"),
		repeatmasker_ok = "bin/RepeatMasker/repeatmasker.ok"
	shell:
		"""
		echo -e "\n$(date)\tStarting on host: $(hostname) ...\n"
		basedir=$(pwd)

		if [[ "{params.repbase}" == "None" || ! -f {params.repbase} ]]
		then
			echo -e "No Repbase Repeatmasker library provided - ok"
		else
			echo -e "Repbase Repatmasker library provided: {params.repbase} - ok"
		fi
		echo -e "Setting up RepeatMasker in '$(pwd)/bin/RepeatMasker/'"
		bin/setup_Repeatmasker.sh bin/ {params.repbase}
		touch {output.repeatmasker_ok}

		if [[ "{input.maker_tarball}" == "None" || ! -f {input.maker_tarball} ]]
		then
			echo -e "Providing a maker tarball is mandatory. Check if you added the correct path to the config yaml file."
			exit 1
		else
			echo -e "\nSetting up maker in '$(pwd)/bin/maker/'"
			bash bin/setup_maker.sh {input.maker_tarball} bin 
		fi
	"""

