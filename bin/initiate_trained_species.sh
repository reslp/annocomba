#!/bin/bash

from=$1
sample=$2
path="data/database/trained_species/${from}_${sample}/augustus"

echo -e "{\"augustus\": [{\"version\": \"AUGUSTUS (3.3.2)\", \"source\": \"annocomba via $from\", \"date\": \"$(date)\", \"path\": \"$path\"}], \"genemark\": [{}], \"codingquarry\": [{}], \"snap\": [{}], \"glimmerhmm\": [{}]}"
