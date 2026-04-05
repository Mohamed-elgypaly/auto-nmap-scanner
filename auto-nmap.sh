#!/bin/bash
read -p "Please enter your IP or Network (e.g. 192.168.1.0/24): " target
read -p "Please enter file name : " file
mkdir -p "$file"
cd "$file"
nmap  -sn $target -oG alive_hosts.txt
grep "Up"  alive_hosts.txt | awk '{print $2}' > IPS_targets.txt


nmap -sV -T3 -iL IPS_targets.txt -oN report.txt
