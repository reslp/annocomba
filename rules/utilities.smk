import pandas as pd
import numpy as np
import os
import glob
from math import ceil
from pathlib import Path
from subprocess import call

sample_data = pd.read_table(config["samples"], header=0, keep_default_na=False).set_index("sample", drop=False)
#sample_data["taxid"] = np.where(pd.isnull(sample_data["taxid"]),sample_data["taxid"],sample_data["taxid"].astype(str))
print(config)
if config["select"] == "all":
	print("Will analyze all samples.")
else:
	print("Will only analyze samples:", config["select"])

if config["exclude"] != "none":
	print("Will exlude samples from analysis:", config["exclude"])

# useful variable definition:
WD=os.getcwd()

def get_sample_selection():
	sample_data = pd.read_table(config["samples"], header=0, delim_whitespace=True).set_index("sample", drop=False)
	#return sample_data.index.tolist()
	if config["select"] == "all":
		if config["exclude"] != "none":
			return [s for s in sample_data.index.tolist() if s not in config["exclude"].split(",")] 	
		else:
			return sample_data.index.tolist()
	else:
		return config["select"].split(",")

def targets_for_funannotate_post(sample_list):
	sample_data = pd.read_table(config["samples"], header=0, keep_default_na=True).set_index("sample", drop=False)
	file_list = []
	if "maker" in config["predict"]["predict_post"]:
		for s in sample_list:
			file_list.append("checkpoints/"+s+"/FUNANNOTATE_tarpredict-post_maker.done")
	if "braker" in config["predict"]["predict_post"]:
		for s in sample_list:
			file_list.append("checkpoints/"+s+"/FUNANNOTATE_tarpredict-post_braker.done")
	if "funannotate" in config["predict"]["predict_post"]:
		for s in sample_list:
			file_list.append("checkpoints/"+s+"/FUNANNOTATE_tarpredict-post_funannotate.done")
	if "all" in config["predict"]["predict_post"]:
		for s in sample_list:
			file_list.append("checkpoints/"+s+"/FUNANNOTATE_tarpredict-post_all.done")
	print(file_list)
	return file_list

def fetch_funannotate_post_braker_protrna(wildcards):
	if "protein+RNA" in config["braker"]["workflow_version"] and len(sample_data.loc[wildcards.sample, ["rnaseq_sets_ids"]].values[0]) and len(sample_data.loc[wildcards.sample, ["rnaseq_sets_dir"]].values[0]):
		print("Running funannotate post braker 'protein+RNA'")
		return "results/"+wildcards.sample+"/BRAKER-PROT-RNA/braker.gff3"
#		return ["results/"+wildcards.sample+"/BRAKER-PROT-RNA/braker.gff3", "results/"+wildcards.sample+"/BRAKER-PROT-RNA/species.tar.gz"]
	else:
		return []
def fetch_funannotate_post_braker_protein(wildcards):
	if "protein" in config["braker"]["workflow_version"]:
		print("Running funannotate post braker 'protein'")
		return "results/"+wildcards.sample+"/BRAKER-PROTEIN/braker.gff3"
	else:
		return []
def fetch_funannotate_post_funannotate(wildcards):			
	print("Running funannotate post funannotate")
	return "results/"+wildcards.sample+"/FUNANNOTATE-direct/"+wildcards.sample+"_preds/predict_results/"+wildcards.sample+".gff3"

def targets_for_braker(samples):
	sample_data = pd.read_table(samples, header=0, keep_default_na=True).set_index("sample", drop=False)
	sample_list = []
	file_list = []
	if config["select"] == "all":
		if config["exclude"] != "none":
			sample_list = [s for s in sample_data.index.tolist() if s not in config["exclude"].split(",")] 	
		else:
			sample_list = sample_data.index.tolist()
	else:
		sample_list = [s for s in sample_data.index.tolist() if s in config["select"].split(",")]

	if "protein" in config["braker"]["workflow_version"]:
		for s in sample_list:
#			file_list.append("results/"+s+"/BRAKER-PROTEIN/braker.ok")
			file_list.append("results/"+s+"/BRAKER-PROTEIN/BRAKER-PROTEIN_targz.done")
			
	if "protein+RNA" in config["braker"]["workflow_version"]:
		data = sample_data.dropna(subset=['rnaseq_sets_dir', 'rnaseq_sets_ids'])
#		print(data)
		for s in data.index.tolist():
			if s in sample_list:
#				file_list.append("results/"+s+"/BRAKER-PROT-RNA/braker.ok")
				file_list.append("results/"+s+"/BRAKER-PROT-RNA/BRAKER-PROT-RNA_targz.done")

	return file_list

# this function determines which functional annotations should be performed. It requires the config parameter annotations provided by the annocomba script.
def determine_annotations():
	files = []
	if config["annotations"] == "interproscan":
		for sample in get_sample_selection():
			files.append("checkpoints/"+sample+"/split_proteins.ok")
			files.append("checkpoints/"+sample+"/aggregate_INTERPROSCAN.done")
	if config["annotations"] == "eggnog":
		for sample in get_sample_selection():
			files.append("checkpoints/"+sample+"/eggnog.done")
	if config["annotations"] == "remote":
		for sample in get_sample_selection():
			files.append("checkpoints/"+sample+"/FUNANNOTATE_remote.done")
	if config["annotations"] == "edta":
		for sample in get_sample_selection():
			files.append("checkpoints/"+sample+"/EDTA.done")
	if config["annotations"] == "all":
		for sample in get_sample_selection():
			files.append("checkpoints/"+sample+"/split_proteins.ok")
			files.append("checkpoints/"+sample+"/aggregate_INTERPROSCAN.done")
			files.append("checkpoints/"+sample+"/FUNANNOTATE_remote.done")
			files.append("checkpoints/"+sample+"/eggnog.done")
			files.append("checkpoints/"+sample+"/EDTA.done")
	return files

#sample_data = pd.read_table(config["samples"]).set_index("sample", drop=False)
#def get_assembly_path(wildcards):
#	# this is to get the assembly path information for the sample from the CSV file
#	pathlist = []
#	#quick check if path is absolute. if not make it absolute
#	for path in sample_data.loc[wildcards.sample, ["assembly_path"]].to_list():
#		if os.path.isabs(path):
#			pathlist.append(path)
#		else:
#			pathlist.append(os.path.abspath(path))	
#	return pathlist

def get_edta_parameters(wildcards):
	args_string = ""
	#if str(samples.loc[wildcards.sample, "exclude"]) != "nan":
	#	args_string += "--exclude %s " % str(samples.loc[wildcards.sample, "exclude"])
	#if str(samples.loc[wildcards.sample, "cds"]) != "nan":
	#	args_string += "--cds %s " % str(samples.loc[wildcards.sample, "cds"])
	return args_string


def get_contig_prefix(wildcards):
	return sample_data.loc[wildcards.sample, ["contig_prefix"]].to_list()

def get_premasked_state(wildcards):
	return sample_data.loc[wildcards.sample, ["premasked"]].to_list()[-1]

def get_rnaseq_id(wildcards):
	return sample_data.loc[wildcards.sample, ["rnaseq_sets_ids"]].to_list()

def get_rnaseq_dir(wildcards):
	return sample_data.loc[wildcards.sample, ["rnaseq_sets_dir"]].to_list()

def trigger_hisat2(wildcards):
	filepath = sample_data.loc[wildcards.sample, ["rnaseq_sets_dir"]].to_list()
	prefix = sample_data.loc[wildcards.sample, ["rnaseq_sets_ids"]].to_list()
	file1 = filepath[0]+"/"+prefix[0]+"_1.fastq.gz"
	file2 = filepath[0]+"/"+prefix[0]+"_2.fastq.gz"
	# print("FILEPATH = ", file1)
	if os.path.exists(file1) and os.path.exists(file2):
		print("RNA-SEQ DATACHECK: Found RNAseq data")
		return "results/"+wildcards.sample+"/RNAseq_mapping/"+wildcards.sample+".bam"
	else:
		print("RNA-SEQ DATACHECK: Did not find any RNA-seq data")
		return []

def trigger_bam2hints(wildcards):
	if config["augustus"]["hints_from"] == "bam":
		filepath = sample_data.loc[wildcards.sample, ["rnaseq_sets_dir"]].to_list()
		prefix = sample_data.loc[wildcards.sample, ["rnaseq_sets_ids"]].to_list()
		file1 = filepath[0]+"/"+prefix[0]+"_1.fastq.gz"
		file2 = filepath[0]+"/"+prefix[0]+"_2.fastq.gz"
		# print("FILEPATH = ", file1)
		if os.path.exists(file1) and os.path.exists(file2):
			return "results/"+wildcards.sample+"/RNAseq_mapping/"+wildcards.sample+".hints_bam.gff"
		else:
			return []
	
def trigger_vipsania(wildcards):
	if config["abinitio"]["vipsania"]["include"]: 
		print("vipsania ab-initio prediction switched on")
		return "results/"+wildcards.sample+"/VIPASANIA/"+wildcards.sample+".vipsania."+config["abinitio"]["vipsania"]["model"]+".gff3"
	else:
		print("vipsania ab-initio prediction switched off")
		return []

def trigger_tiberius(wildcards):
	if config["abinitio"]["tiberius"]["include"]:
		print("tiberius ab-initio prediction switched on")
		return "results/"+wildcards.sample+"/TIBERIUS/"+wildcards.sample+".tiberius."+config["abinitio"]["tiberius"]["model"]+".gff3"
	else:
		print("tiberius ab-initio prediction switched off")
		return []

def trigger_helixer(wildcards):
	if config["abinitio"]["helixer"]["include"]: 
		print("helixer ab-initio prediction switched on")
		return "results/"+wildcards.sample+"/HELIXER/"+wildcards.sample+".helixer."+config["abinitio"]["helixer"]["model"]+".gff3"
	else:
		print("helixer ab-initio prediction switched off")
		return []

def get_all_samples(wildcards):
	sam = sample_data["contig_prefix"].tolist()
	sam = [sample+"s" for sample in sam].join()
	return sam

def get_batch_number(wildcards):
	return sample_data.loc[wildcards.sample, ["batches"]].to_list()

def get_transcripts_path(wildcards):
	#get paths to fasta transcript fasta files - if file has prefix identical to sample prefix in data.csv -> assume it's a transcriptome of this species -> MAKER 'est' option
	dic = {'alt_ests': [], 'ests': []}
	# this is the old behavior with a single folder, but now it can be specified in the config.yaml file:
	for f in glob.glob(config["est_evidence_path"]+"/"+sample+"/*"):
		if f.endswith(".fasta") or f.endswith(".fa") or f.endswith(".fas"):
			if f.split("/")[-1].startswith(wildcards.sample):
				print(f+"-> fasta - target species est evidence")
				dic['ests'].append(os.path.abspath(f))
			else:
				print(f+"-> fasta - alternative species est evidence")
				dic['alt_ests'].append(os.path.abspath(f))
	# on top of that let's check for transcript evidence in the samples file:
	which_est = sample_data.loc[wildcards.sample, ["est_type"]].to_list()[0]
	est_path = sample_data.loc[wildcards.sample, ["est_path"]].to_list()[0]
	if not pd.isna(which_est) or not pd.isna(est_path):
		for est_file, w_est in zip(est_path.split(","), which_est.split(",")): # allow multiple files as est specified in tsv file seperated by commas.
			if os.path.isfile(est_file):
				if w_est == "species":
					print("\tWill use", est_file, "as species specific EST evidence")
					dic['ests'].append(os.path.abspath(est_file))
				if w_est == "other":
					print("\tWill use", est_file, "as alternative EST evidence")
					dic['alt_ests'].append(os.path.abspath(est_file))
			elif os.path.isdir(est_file):
				if w_est == "species":
					print("\t","Will use ALL files in", est_file, "as species specific EST evidence.")
					for f in glob.glob(est_file+"/*"):
						if os.path.isfile(f):
							dic['ests'].append(os.path.abspath(f))
				if w_est == "other":
					print("\t", "Will use ALL files in", est_file, "as alternative EST evidence.")
					for f in glob.glob(est_file+"/*"):
						if os.path.isfile(f):
							dic['alt_ests'].append(os.path.abspath(f))
			else:
				print("\tEST file:", est_file, " specified in samples TSV file not found! Thus it will not be used. Please check!")
	else:
		print("\t" + sample + ": EST evidence in " + config["samples"] + " not specified.")
	# now remove redundant files in case there are any:
	dic["alt_ests"] = list(dict.fromkeys(dic["alt_ests"] ))
	dic["ests"] = list(dict.fromkeys(dic["ests"] ))

	return dic


print("Checking for EST evidence files (eg. transcriptome assemblies) per sample:")
for sample in sample_data.index.values.tolist():
	for f in glob.glob(config["est_evidence_path"]+"/"+sample+"/*"):
		if f.endswith(".fasta") or f.endswith(".fa") or f.endswith(".fas"):
			if f.split("/")[-1].startswith(sample):
				print("\t" + sample + ": " + f + "-> fasta - target species est evidence in " + config["est_evidence_path"])
			else:
				print("\t" + sample + ": " + f + "-> fasta - alternative species est evidence in "+ config["est_evidence_path"])
	which_est = sample_data.loc[sample, ["est_type"]].to_list()[0]
	est_path = sample_data.loc[sample, ["est_path"]].to_list()[0]
	if not pd.isna(which_est) and not pd.isna(est_path):
		for est_file, w_est in zip(est_path.split(","), which_est.split(",")): # allow multiple files as est specified in tsv file seperated by commas.
			if os.path.isfile(est_file):
				if w_est == "species":
					print("\t","Will use", est_file, "as species specific EST evidence")
				if w_est == "other":
					print("\t", "Will use", est_file, "as alternative EST evidence")
			elif os.path.isdir(est_file):
				if w_est == "species":
					print("\t",sample+":","Will use ALL files in", est_file, "as species specific EST evidence")
					print("\t"," ".join([f for f in glob.glob(est_file+"/*") if os.path.isfile(f)]))
				if w_est == "other":
					print("\t",sample+":", "Will use ALL files in", est_file, "as alternative EST evidence")
					print("\t"," ".join([f for f in glob.glob(est_file+"/*") if os.path.isfile(f)]))
			else:
				print("\t","EST file:", est_file, " specified in samples TSV file not found! Thus it will not be used. Please check!")
	else:
		print("\t" + sample + ": EST evidence in " + config["samples"] + " not specified.")

# code to calculate and prepare the number of batches so that snakemake knows how many jobs to spawn
dic = {'sample': [], 'unit': []}
unitdict = {}
print("Counting batches per sample:")
for sample in sample_data.index.values.tolist():
	counter = sample_data.loc[sample, ["batches"]].to_list()
	counter = int(counter.pop())
	print("\t"+sample+" - n="+str(counter))
	unitdict[sample] = []
	for i in range(1,counter+1):
		dic['sample'].append(sample)
		dic['unit'].append(str(i).zfill(4))
		unitdict[sample].append(str(i).zfill(4))
	units = pd.DataFrame(dic).set_index(['sample','unit'], drop=False)

#make dictionary combining the sample names and contig_prefixes
dic = {'sample': [], 'contig_prefix': []}

for sample in set(sample_data.index.values.tolist()):
    contig_prefix = sample_data.loc[sample, ["contig_prefix"]].values[0]
    dic["sample"].append(sample)
    dic["contig_prefix"].append(contig_prefix)

sample_prefix_units = pd.DataFrame(dic).set_index(['sample','contig_prefix'], drop=False)
sample_prefix_units.index = sample_prefix_units.index.set_levels(
    [i.astype(str) for i in sample_prefix_units.index.levels])  # enforce str in index

