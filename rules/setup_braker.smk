rule setup_braker:
	output:	
		"bin/BRAKER/setup.ok"
	singularity:
		config["containers"]["braker"]
	shell:
		"""
		rsync -avpuzP --relative /opt/./BRAKER/scripts bin/
		cp bin/braker.annocomba.pl bin/BRAKER/scripts/braker.pl
		touch {output}
		"""
