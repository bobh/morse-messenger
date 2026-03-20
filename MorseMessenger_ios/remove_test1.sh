#!/bin/bash
# Script to remove Test 1 filter reset code

echo "Removing Test 1 filter state reset..."

# Remove the test code between the markers
sed -i '' '/=== TEST 1: Reset filter state to prevent clicks between tones ===/,/=== END TEST 1 ===/d' AudioEngine.swift

echo "Test 1 removed. The filter state reset code has been removed from AudioEngine.swift"
echo "The code has been restored to the previous state."