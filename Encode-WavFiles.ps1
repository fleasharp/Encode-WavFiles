# ==========================================
# WAV File Encoder Script (Pure .NET - No FFmpeg Required)
# Ensures all WAV files are PCM 16-bit, 44.1 kHz
# ==========================================

# CONFIGURATION: Set your WAV files folder path here
$WavFolderPath = "C:\Resources\Raw\Wavs"

# Output folder for processed files (if you want to keep originals)
# Leave empty to overwrite originals
$OutputFolder = ""  # e.g., "C:\Output\ProcessedWavs"

# Audio channels: 1 = mono, 2 = stereo, 0 = preserve original
$TargetChannels = 0  # Set to 0 to preserve original mono/stereo

# ==========================================
# .NET WAV Processing Functions
# ==========================================

Add-Type -TypeDefinition @"
using System;
using System.IO;

public class WavInfo {
    public int Channels;
    public int SampleRate;
    public int BitsPerSample;
    public int AudioFormat;
    public long DataSize;
    public long DataOffset;
    
    public bool IsPcm16_44100 {
        get {
            return AudioFormat == 1 && BitsPerSample == 16 && SampleRate == 44100;
        }
    }
}

public class WavProcessor {
    public static WavInfo ReadWavHeader(string filePath) {
        using (FileStream fs = new FileStream(filePath, FileMode.Open, FileAccess.Read))
        using (BinaryReader reader = new BinaryReader(fs)) {
            WavInfo info = new WavInfo();
            
            // Read RIFF header
            string riff = new string(reader.ReadChars(4));
            if (riff != "RIFF") throw new Exception("Not a valid WAV file (missing RIFF)");
            
            reader.ReadInt32(); // File size
            string wave = new string(reader.ReadChars(4));
            if (wave != "WAVE") throw new Exception("Not a valid WAV file (missing WAVE)");
            
            // Find fmt chunk
            while (fs.Position < fs.Length) {
                string chunkId = new string(reader.ReadChars(4));
                int chunkSize = reader.ReadInt32();
                
                if (chunkId == "fmt ") {
                    info.AudioFormat = reader.ReadInt16();
                    info.Channels = reader.ReadInt16();
                    info.SampleRate = reader.ReadInt32();
                    reader.ReadInt32(); // Byte rate
                    reader.ReadInt16(); // Block align
                    info.BitsPerSample = reader.ReadInt16();
                    
                    // Skip remaining fmt data
                    if (chunkSize > 16) {
                        reader.ReadBytes(chunkSize - 16);
                    }
                }
                else if (chunkId == "data") {
                    info.DataSize = chunkSize;
                    info.DataOffset = fs.Position;
                    break;
                }
                else {
                    reader.ReadBytes(chunkSize);
                }
            }
            
            return info;
        }
    }
    
    public static void ConvertToPcm16(string inputPath, string outputPath, int targetChannels) {
        WavInfo info = ReadWavHeader(inputPath);
        
        using (FileStream inFs = new FileStream(inputPath, FileMode.Open, FileAccess.Read))
        using (BinaryReader reader = new BinaryReader(inFs))
        using (FileStream outFs = new FileStream(outputPath, FileMode.Create, FileAccess.Write))
        using (BinaryWriter writer = new BinaryWriter(outFs)) {
            
            // Determine output channels
            int outChannels = targetChannels > 0 ? targetChannels : info.Channels;
            
            // Seek to data
            inFs.Seek(info.DataOffset, SeekOrigin.Begin);
            
            // Read all audio data
            byte[] audioData = reader.ReadBytes((int)info.DataSize);
            
            // Convert audio data
            short[] samples = ConvertToInt16Samples(audioData, info);
            short[] resampled = ResampleTo44100(samples, info.SampleRate, info.Channels);
            short[] channelConverted = ConvertChannels(resampled, info.Channels, outChannels);
            
            // Write WAV file
            WriteWavFile(writer, channelConverted, outChannels, 44100, 16);
        }
    }
    
    private static short[] ConvertToInt16Samples(byte[] data, WavInfo info) {
        int sampleCount = data.Length / (info.BitsPerSample / 8);
        short[] samples = new short[sampleCount];
        
        if (info.BitsPerSample == 16 && info.AudioFormat == 1) {
            // PCM 16-bit - direct copy
            Buffer.BlockCopy(data, 0, samples, 0, data.Length);
        }
        else if (info.BitsPerSample == 8) {
            // 8-bit unsigned to 16-bit signed
            for (int i = 0; i < sampleCount; i++) {
                samples[i] = (short)((data[i] - 128) * 256);
            }
        }
        else if (info.BitsPerSample == 24) {
            // 24-bit to 16-bit
            for (int i = 0; i < sampleCount; i++) {
                int sample24 = data[i * 3] | (data[i * 3 + 1] << 8) | (data[i * 3 + 2] << 16);
                if (sample24 >= 0x800000) sample24 -= 0x1000000;
                samples[i] = (short)(sample24 >> 8);
            }
        }
        else if (info.BitsPerSample == 32 && info.AudioFormat == 3) {
            // 32-bit float to 16-bit
            for (int i = 0; i < sampleCount; i++) {
                float f = BitConverter.ToSingle(data, i * 4);
                samples[i] = (short)(Math.Max(-1.0f, Math.Min(1.0f, f)) * 32767);
            }
        }
        else if (info.BitsPerSample == 32 && info.AudioFormat == 1) {
            // 32-bit int to 16-bit
            for (int i = 0; i < sampleCount; i++) {
                int sample32 = BitConverter.ToInt32(data, i * 4);
                samples[i] = (short)(sample32 >> 16);
            }
        }
        
        return samples;
    }
    
    private static short[] ResampleTo44100(short[] samples, int srcRate, int channels) {
        if (srcRate == 44100) return samples;
        
        double ratio = 44100.0 / srcRate;
        int srcFrames = samples.Length / channels;
        int dstFrames = (int)(srcFrames * ratio);
        short[] output = new short[dstFrames * channels];
        
        for (int i = 0; i < dstFrames; i++) {
            double srcPos = i / ratio;
            int srcIdx = (int)srcPos;
            double frac = srcPos - srcIdx;
            
            if (srcIdx >= srcFrames - 1) srcIdx = srcFrames - 2;
            
            for (int ch = 0; ch < channels; ch++) {
                int idx1 = srcIdx * channels + ch;
                int idx2 = (srcIdx + 1) * channels + ch;
                
                // Linear interpolation
                double val = samples[idx1] * (1 - frac) + samples[idx2] * frac;
                output[i * channels + ch] = (short)Math.Max(-32768, Math.Min(32767, val));
            }
        }
        
        return output;
    }
    
    private static short[] ConvertChannels(short[] samples, int srcChannels, int dstChannels) {
        if (srcChannels == dstChannels) return samples;
        
        int frames = samples.Length / srcChannels;
        short[] output = new short[frames * dstChannels];
        
        if (srcChannels == 2 && dstChannels == 1) {
            // Stereo to mono - average channels
            for (int i = 0; i < frames; i++) {
                int avg = (samples[i * 2] + samples[i * 2 + 1]) / 2;
                output[i] = (short)avg;
            }
        }
        else if (srcChannels == 1 && dstChannels == 2) {
            // Mono to stereo - duplicate channel
            for (int i = 0; i < frames; i++) {
                output[i * 2] = samples[i];
                output[i * 2 + 1] = samples[i];
            }
        }
        
        return output;
    }
    
    private static void WriteWavFile(BinaryWriter writer, short[] samples, int channels, int sampleRate, int bitsPerSample) {
        int byteRate = sampleRate * channels * (bitsPerSample / 8);
        int blockAlign = channels * (bitsPerSample / 8);
        int dataSize = samples.Length * 2;
        
        // RIFF header
        writer.Write("RIFF".ToCharArray());
        writer.Write(36 + dataSize);
        writer.Write("WAVE".ToCharArray());
        
        // fmt chunk
        writer.Write("fmt ".ToCharArray());
        writer.Write(16); // Chunk size
        writer.Write((short)1); // Audio format (PCM)
        writer.Write((short)channels);
        writer.Write(sampleRate);
        writer.Write(byteRate);
        writer.Write((short)blockAlign);
        writer.Write((short)bitsPerSample);
        
        // data chunk
        writer.Write("data".ToCharArray());
        writer.Write(dataSize);
        
        // Write samples
        byte[] bytes = new byte[samples.Length * 2];
        Buffer.BlockCopy(samples, 0, bytes, 0, bytes.Length);
        writer.Write(bytes);
    }
}
"@

# ==========================================
# Script starts here
# ==========================================

# Check if folder exists
if (-not (Test-Path $WavFolderPath)) {
    Write-Host "[ERROR] Folder not found: $WavFolderPath" -ForegroundColor Red
    exit 1
}

# Setup output folder
if ($OutputFolder) {
    if (-not (Test-Path $OutputFolder)) {
        New-Item -ItemType Directory -Path $OutputFolder -Force | Out-Null
        Write-Host "[OK] Created output folder: $OutputFolder" -ForegroundColor Green
    }
}

# Get all WAV files
$wavFiles = Get-ChildItem -Path $WavFolderPath -Filter "*.wav" -File

if ($wavFiles.Count -eq 0) {
    Write-Host "[WARNING] No WAV files found in: $WavFolderPath" -ForegroundColor Yellow
    exit 0
}

Write-Host "`n==========================================`n" -ForegroundColor Cyan
Write-Host "Found $($wavFiles.Count) WAV file(s) to process`n" -ForegroundColor Cyan

$processedCount = 0
$skippedCount = 0
$errorCount = 0

foreach ($file in $wavFiles) {
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "File: $($file.Name)" -ForegroundColor White
    Write-Host "Size: $([math]::Round($file.Length / 1KB, 2)) KB" -ForegroundColor Gray
    
    try {
        # Read WAV file information
        $info = [WavProcessor]::ReadWavHeader($file.FullName)
        
        $formatName = switch ($info.AudioFormat) {
            1 { "PCM" }
            3 { "IEEE Float" }
            6 { "A-law" }
            7 { "mu-law" }
            default { "Unknown (Code: $($info.AudioFormat))" }
        }
        
        $channelName = switch ($info.Channels) {
            1 { "Mono" }
            2 { "Stereo" }
            default { "$($info.Channels) channels" }
        }
        
        # Calculate duration and bitrate
        $bytesPerSample = $info.BitsPerSample / 8
        $samplesPerChannel = $info.DataSize / ($bytesPerSample * $info.Channels)
        $durationSeconds = $samplesPerChannel / $info.SampleRate
        $bitrate = ($info.SampleRate * $info.BitsPerSample * $info.Channels) / 1000
        
        Write-Host "`nCurrent Encoding Details:" -ForegroundColor Yellow
        Write-Host "  Audio Format:  $formatName" -ForegroundColor Gray
        Write-Host "  Bit Depth:     $($info.BitsPerSample)-bit" -ForegroundColor Gray
        Write-Host "  Sample Rate:   $($info.SampleRate) Hz" -ForegroundColor Gray
        Write-Host "  Channels:      $channelName" -ForegroundColor Gray
        Write-Host "  Duration:      $([math]::Round($durationSeconds, 2)) seconds" -ForegroundColor Gray
        Write-Host "  Bitrate:       $([math]::Round($bitrate, 0)) kbps" -ForegroundColor Gray
        Write-Host "  Data Size:     $([math]::Round($info.DataSize / 1KB, 2)) KB" -ForegroundColor Gray
        
        # Check if re-encoding is needed
        if ($info.IsPcm16_44100) {
            Write-Host "`n  [OK] Already in required format (PCM 16-bit, 44.1 kHz) - skipping" -ForegroundColor Green
            $skippedCount++
            continue
        }
        
        # Show what needs to change
        Write-Host "`nNeeds Conversion:" -ForegroundColor Yellow
        if ($info.AudioFormat -ne 1) {
            Write-Host "  [!] Format: $formatName -> PCM" -ForegroundColor Cyan
        }
        if ($info.BitsPerSample -ne 16) {
            Write-Host "  [!] Bit Depth: $($info.BitsPerSample)-bit -> 16-bit" -ForegroundColor Cyan
        }
        if ($info.SampleRate -ne 44100) {
            Write-Host "  [!] Sample Rate: $($info.SampleRate) Hz -> 44,100 Hz" -ForegroundColor Cyan
        }
        
        # Determine output path
        if ($OutputFolder) {
            $outputPath = Join-Path $OutputFolder $file.Name
        } else {
            # Use temporary file for in-place replacement
            $outputPath = Join-Path $file.DirectoryName "$($file.BaseName)_temp.wav"
        }
        
        # Show conversion target
        $targetChannelName = if ($TargetChannels -eq 1) { "MONO" } 
                            elseif ($TargetChannels -eq 2) { "STEREO" } 
                            else { $channelName }
        
        Write-Host "`nConverting to: PCM 16-bit, 44,100 Hz, $targetChannelName" -ForegroundColor Green
        Write-Host "Processing..." -ForegroundColor Gray
        
        # Convert the file
        [WavProcessor]::ConvertToPcm16($file.FullName, $outputPath, $TargetChannels)
        
        # If in-place replacement, move temp file to original
        if (-not $OutputFolder) {
            Remove-Item $file.FullName -Force
            Move-Item $outputPath $file.FullName -Force
        }
        
        Write-Host "[OK] Successfully re-encoded!" -ForegroundColor Green
        $processedCount++
        
    } catch {
        Write-Host "`n[ERROR] Failed to process: $($_.Exception.Message)" -ForegroundColor Red
        $errorCount++
        
        # Clean up temp file if it exists
        if ($outputPath -and (Test-Path $outputPath)) {
            Remove-Item $outputPath -Force
        }
    }
}

# Summary
Write-Host "==========================================`n" -ForegroundColor Cyan
Write-Host "Processing complete!" -ForegroundColor Green
Write-Host "  Re-encoded: $processedCount file(s)" -ForegroundColor Green
Write-Host "  Skipped (already correct): $skippedCount file(s)" -ForegroundColor Cyan
Write-Host "  Errors: $errorCount file(s)" -ForegroundColor $(if ($errorCount -gt 0) { "Red" } else { "Gray" })

if ($OutputFolder) {
    Write-Host "`nProcessed files saved to: $OutputFolder" -ForegroundColor White
} else {
    Write-Host "`nOriginal files were updated in-place" -ForegroundColor White
}

Write-Host "`nDone!" -ForegroundColor Green
