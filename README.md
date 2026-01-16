# WAV Encoder

A pure PowerShell script that converts WAV audio files to PCM 16-bit, 44.1 kHz format without requiring external dependencies like FFmpeg.

## Overview

This script ensures all your WAV files are in the standard PCM 16-bit, 44,100 Hz format, which is required by many audio libraries like `Plugin.Maui.Audio` and other frameworks that don't support float or compressed WAV formats.

## Features

✅ **No External Dependencies** - Uses pure .NET code, no FFmpeg or other tools required  
✅ **Comprehensive Format Support** - Converts from various WAV formats:
- 8-bit, 16-bit, 24-bit, 32-bit PCM
- 32-bit IEEE Float WAV files
- Any sample rate to 44.1 kHz
- Mono ↔ Stereo conversion

✅ **Detailed File Analysis** - Shows complete encoding details for each file:
- Audio format (PCM, Float, etc.)
- Bit depth
- Sample rate
- Channels (Mono/Stereo)
- Duration
- Bitrate
- File size

✅ **Smart Processing** - Skips files already in correct format  
✅ **Safe Operation** - Option to preserve originals or convert in-place  
✅ **Color-coded Output** - Easy-to-read progress with status indicators

## Requirements

- Windows PowerShell 5.1 or later (or PowerShell Core)
- .NET Framework (included with Windows)

## Usage

### Basic Setup

1. Download `Encode-WavFiles.ps1`
2. Edit the configuration variables at the top of the script:

```powershell
# Set your WAV files folder path
$WavFolderPath = "C:\Path\To\Your\WavFiles"

# Optional: Set output folder to preserve originals (leave empty to overwrite)
$OutputFolder = ""

# Channel configuration: 0 = preserve, 1 = force mono, 2 = force stereo
$TargetChannels = 0
```

3. Run the script:

```powershell
.\Encode-WavFiles.ps1
```

### Configuration Options

| Variable | Description | Default |
|----------|-------------|---------|
| `$WavFolderPath` | Path to folder containing WAV files | _(must be set)_ |
| `$OutputFolder` | Output folder for converted files (empty = overwrite originals) | `""` |
| `$TargetChannels` | `0` = preserve, `1` = force mono, `2` = force stereo | `0` |

## Output Format

All converted files will be:
- **Format**: PCM (uncompressed)
- **Bit Depth**: 16-bit
- **Sample Rate**: 44,100 Hz
- **Channels**: Mono or Stereo (configurable)

## Example Output

```
==========================================

Found 3 WAV file(s) to process

========================================
File: celebrate_1.wav
Size: 245.67 KB

Current Encoding Details:
  Audio Format:  IEEE Float
  Bit Depth:     32-bit
  Sample Rate:   48000 Hz
  Channels:      Stereo
  Duration:      2.5 seconds
  Bitrate:       3072 kbps
  Data Size:     240.5 KB

Needs Conversion:
  [!] Format: IEEE Float -> PCM
  [!] Bit Depth: 32-bit -> 16-bit
  [!] Sample Rate: 48000 Hz -> 44,100 Hz

Converting to: PCM 16-bit, 44,100 Hz, Stereo
Processing...
[OK] Successfully re-encoded!

========================================

Processing complete!
  Re-encoded: 2 file(s)
  Skipped (already correct): 1 file(s)
  Errors: 0 file(s)

Original files were updated in-place

Done!
```

## Why This Script?

Many audio frameworks and plugins (like `Plugin.Maui.Audio`) only support PCM WAV files and will fail to play files in other formats:

- ❌ 32-bit Float WAV files
- ❌ 24-bit or 8-bit WAV files
- ❌ Compressed or encoded WAV files
- ❌ Non-standard sample rates

This script ensures all your WAV files are in a universally compatible format.

## Technical Details

The script includes a complete WAV file processor written in C# (compiled on-the-fly by PowerShell):

- **WAV Parser**: Reads RIFF/WAVE headers and chunk structure
- **Format Converter**: Handles PCM and Float format conversions
- **Resampler**: Linear interpolation for sample rate conversion
- **Channel Mixer**: Converts between mono and stereo

All processing is done in memory for optimal performance.

## Troubleshooting

**Script won't run / execution policy error:**
```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

**"Not a valid WAV file" error:**  
The file may be corrupted or in an unsupported container format. Try opening it in an audio editor and re-exporting as WAV.

**Files sound distorted after conversion:**  
This is rare but can happen with very quiet or very loud files. The script uses proper audio level clamping to prevent clipping.

## License

MIT License - Feel free to use and modify for your projects.

## Contributing

Issues and pull requests are welcome! This script was created to solve a specific need for .NET MAUI audio projects but can be useful for any audio processing workflow.

## Author

Created for processing WAV files for .NET MAUI applications that require PCM 16-bit, 44.1 kHz format.
