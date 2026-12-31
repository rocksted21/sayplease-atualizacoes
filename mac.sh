#!/bin/bash
S="$PWD/saida/$1"; mkdir -p "$S"; exec > "$S/variantes.txt" 2>&1
python3 variantes.py
