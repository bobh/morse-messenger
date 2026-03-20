#!/usr/bin/env python3
"""
Strip all metadata from PNG image for App Store submission
"""

from PIL import Image
import sys
import os

def clean_png(input_path, output_path):
    """Remove all metadata from PNG image"""
    try:
        # Open the image
        img = Image.open(input_path)
        
        # Create a new image without metadata
        # Convert to RGB if necessary (removing alpha if present)
        if img.mode in ('RGBA', 'LA', 'P'):
            # Keep RGBA for transparency
            clean_img = Image.new('RGBA', img.size)
            clean_img.putdata(list(img.getdata()))
        else:
            clean_img = Image.new('RGB', img.size)
            clean_img.putdata(list(img.getdata()))
        
        # Save without any metadata
        clean_img.save(output_path, 'PNG', optimize=True)
        
        print(f"Successfully cleaned image: {output_path}")
        
        # Print file sizes for comparison
        original_size = os.path.getsize(input_path)
        new_size = os.path.getsize(output_path)
        print(f"Original size: {original_size:,} bytes")
        print(f"Cleaned size: {new_size:,} bytes")
        print(f"Size reduction: {original_size - new_size:,} bytes")
        
    except Exception as e:
        print(f"Error: {e}")
        sys.exit(1)

if __name__ == "__main__":
    input_file = "/Users/bobh/Desktop/MorseMessengerNew/MorseMessenger_mac/AI_Morse_robot.PNG"
    output_file = "/Users/bobh/Desktop/MorseMessengerNew/AI_Morse_robot_clean.PNG"
    clean_png(input_file, output_file)