#!/bin/zsh
# Compiles the promo renderer to the given path.
cd "$(dirname "$0")/../Sources" && swiftc -O -wmo -o "$1" $(ls *.swift | grep -v -e main.swift -e SelfTest.swift) ../promo/main.swift
