# A flexible genome annotation pipeline combining funannotate, BRAKER, MAKER, and various ab-initio predictors, using snakemake and singularity

## **Prerequisites**

- globally installed singularity 3.4.1+ 
- Access to a Linux based HPC cluster (local execution is possible but discouraged)
- globally installed SLURM, SGE or TORQUE job management system.
- optional - installed snakemake __6.0.2__ (eg. in an anaconda environment), but annocomba will take of that automatically if needed

## IMPORTANT

Annocomba is still under developement. While everything generally works, it can also happen that you will run into problems.


## Getting annocomba

Installing annocomba is simple. You need to clone the repository and you are good to go. The only other thing that is needed is singularity.

>[!TIP]
>Upon first execution of `./annocomba` the pipeline will automatically check if singularity and snakemake are available. If snakemake is missing it will install it locally using pixi. You don't have to worry about it. 

```
$ git clone --recursive https://github.com/reslp/annocomba.git
$ cd annocomba
$ ./annocomba


			     Welcome to annocomba v0.1.2

Usage: annocomba <command> <arguments>
Commands:
	setup			Setup pipeline
	call-genes		De-novo gene-calling using different software
	annotate		Produce functional annotations for called genes

	util			Utilities
	-v, --version 		Print version
	-h, --help		Display help
Examples:
	To see options for the setup step:
	./annocomba setup -h

```

>[!TIP]
>If you have apptainer instead of singularity installed on your system, you'll need to run one more preparation step to patch the snakemake version annocomba is developed on.
>`./annocomba util patch-snakemake`

## Setup

While annocomba itself only has two dependencies (Singuilarity and Snakemake) there are a few additional dependencies which are required to unlock its full functionality.

We are working on a detailed manual page for the setup, please be patient. For now you can see if you can make sense of the instructions [here](https://github.com/reslp/annocomba/blob/master/HOWTO.setup).


## Rulegraph

The following rulegraph shows the complete annocomba call-genes procedure with all modules switched on and all kinds of evidence (external proteins, transcripts, RNAseq data).
```bash
./annocomba call-genes \
	--config-file data/config.yaml \
	--all \
	--verbose --dry
```


<img src="https://github.com/reslp/annocomba/blob/master/rulegraph.all.png" eight="500">

## Issues (inherited from smsi-funannotate):
- Sauron: There is a strange issue with RepeatMasker. For some reason it does not run. ReapearMasking with TanTan works fine.
- Sauron: I have had many jobs failing due to a singularity error: `FATAL:   container creation failed: failed to resolved session directory`. This does not occur on VSC. From the extended message: `Activating singularity image /cl_tmp/reslph/projects/xylographa_fun/.snakemake/singularity/195cc8bdbe1d3f304062822f8f4f06ce.simg
FATAL:   container creation failed: failed to resolved session directory /usertmp/singularity/mnt/session: lstat /tmp/singularity: no such file or directory` I assume it has to do with the tmp directory not being present. I have seen this after the jobs have been in the queue for a week (and other jobs ran fine). Maybe the /tmp directory is automatically deleted from time to time which causes this error.


