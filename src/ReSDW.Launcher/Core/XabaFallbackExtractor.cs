using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using K4os.Compression.LZ4;
using ReSDW.Launcher.Localization;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Self-contained managed C# extractor for .NET 9 Android ELF-wrapped XABA v2/v1
/// assembly stores and XALZ LZ4-compressed assemblies (fallback when Rust .so is absent).
/// </summary>
public static class XabaFallbackExtractor
{
    public static int ExtractFromApk(string apkPath, string outDir)
    {
        using var zip = ZipFile.OpenRead(apkPath);
        ZipArchiveEntry? blobEntry =
            zip.GetEntry("lib/arm64-v8a/libassemblies.arm64-v8a.blob.so")
            ?? zip.GetEntry("assemblies/assemblies.arm64_v8a.blob")
            ?? zip.GetEntry("assemblies/assemblies.blob")
            ?? zip.Entries.FirstOrDefault(e => e.FullName.Contains("libassemblies.") && e.FullName.EndsWith(".blob.so"));

        if (blobEntry == null)
            throw new FileNotFoundException(HostStrings.Format("game.xabaMissing", apkPath));

        using var ms = new MemoryStream((int)blobEntry.Length);
        using (var s = blobEntry.Open()) s.CopyTo(ms);
        return ExtractBlob(ms.ToArray(), outDir);
    }

    public static int ExtractBlob(byte[] blob, string outDir)
    {
        ReadOnlySpan<byte> xaba = UnwrapElfPayload(blob);
        if (xaba.Length < 20 || xaba[0] != (byte)'X' || xaba[1] != (byte)'A' || xaba[2] != (byte)'B' || xaba[3] != (byte)'A')
            throw new InvalidDataException(HostStrings.Get("game.xabaHeader"));

        uint version = BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(4, 4));
        int entryCount = (int)BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(8, 4));
        int indexSize = (int)BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(16, 4));
        uint fmtVer = version & 0xFF;

        Directory.CreateDirectory(outDir);

        for (int i = 0; i < entryCount; i++)
        {
            int dataOff;
            int dataSize;
            if (fmtVer >= 2)
            {
                int d = 20 + indexSize + i * 28;
                dataOff = (int)BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(d + 4, 4));
                dataSize = (int)BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(d + 8, 4));
            }
            else
            {
                int d = 20 + i * 24;
                dataOff = (int)BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(d, 4));
                dataSize = (int)BinaryPrimitives.ReadUInt32LittleEndian(xaba.Slice(d + 4, 4));
            }

            ReadOnlySpan<byte> raw = xaba.Slice(dataOff, dataSize);
            byte[] dllBytes;
            if (raw.Length >= 12 && raw[0] == (byte)'X' && raw[1] == (byte)'A' && raw[2] == (byte)'L' && raw[3] == (byte)'Z')
            {
                int uncompLen = (int)BinaryPrimitives.ReadUInt32LittleEndian(raw.Slice(8, 4));
                dllBytes = new byte[uncompLen];
                int decoded = LZ4Codec.Decode(raw.Slice(12), dllBytes);
                if (decoded != uncompLen)
                    throw new InvalidDataException(HostStrings.Format("game.sizeMismatch", i, decoded, uncompLen));
            }
            else
            {
                dllBytes = raw.ToArray();
            }

            string name = SanitizeName(ReadDotNetModuleName(dllBytes), i);
            File.WriteAllBytes(Path.Combine(outDir, name), dllBytes);
        }

        return entryCount;
    }

    private static ReadOnlySpan<byte> UnwrapElfPayload(byte[] data)
    {
        if (data.Length >= 64 && data[0] == 0x7F && data[1] == (byte)'E' && data[2] == (byte)'L' && data[3] == (byte)'F' && data[4] == 2)
        {
            long shoff = (long)BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(40, 8));
            int shentsize = BinaryPrimitives.ReadUInt16LittleEndian(data.AsSpan(58, 2));
            int shnum = BinaryPrimitives.ReadUInt16LittleEndian(data.AsSpan(60, 2));
            int shstrndx = BinaryPrimitives.ReadUInt16LittleEndian(data.AsSpan(62, 2));

            int shstrHdr = (int)shoff + shstrndx * shentsize;
            int shstrOff = (int)BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(shstrHdr + 24, 8));
            int shstrSize = (int)BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(shstrHdr + 32, 8));

            for (int i = 0; i < shnum; i++)
            {
                int hdr = (int)shoff + i * shentsize;
                int nameOff = (int)BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(hdr, 4));
                int strStart = shstrOff + nameOff;
                int strEnd = Array.IndexOf(data, (byte)0, strStart, Math.Max(0, shstrOff + shstrSize - strStart));
                if (strEnd > strStart && Encoding.ASCII.GetString(data, strStart, strEnd - strStart) == "payload")
                {
                    int secOff = (int)BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(hdr + 24, 8));
                    int secSize = (int)BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(hdr + 32, 8));
                    return data.AsSpan(secOff, secSize);
                }
            }
        }
        int idx = IndexOfMagic(data, "XABA"u8);
        if (idx >= 0) return data.AsSpan(idx);
        return data;
    }

    private static int IndexOfMagic(byte[] hay, ReadOnlySpan<byte> needle)
    {
        for (int i = 0; i <= hay.Length - needle.Length; i++)
        {
            if (hay.AsSpan(i, needle.Length).SequenceEqual(needle))
                return i;
        }
        return -1;
    }

    private static int RvaToOffset(byte[] pe, uint rva)
    {
        int peOff = (int)BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(0x3C, 4));
        int numSec = BinaryPrimitives.ReadUInt16LittleEndian(pe.AsSpan(peOff + 6, 2));
        int optSize = BinaryPrimitives.ReadUInt16LittleEndian(pe.AsSpan(peOff + 20, 2));
        int secOff = peOff + 24 + optSize;
        for (int i = 0; i < numSec; i++)
        {
            int s = secOff + i * 40;
            uint vsize = BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(s + 8, 4));
            uint vaddr = BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(s + 12, 4));
            uint rawSize = BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(s + 16, 4));
            uint rawPtr = BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(s + 20, 4));
            if (rva >= vaddr && rva < vaddr + Math.Max(vsize, rawSize))
                return (int)(rawPtr + (rva - vaddr));
        }
        return -1;
    }

    private static string? ReadDotNetModuleName(byte[] pe)
    {
        try
        {
            if (pe.Length < 128 || pe[0] != (byte)'M' || pe[1] != (byte)'Z') return null;
            int peOff = (int)BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(0x3C, 4));
            int optOff = peOff + 24;
            ushort magic = BinaryPrimitives.ReadUInt16LittleEndian(pe.AsSpan(optOff, 2));
            int ddOff = optOff + (magic == 0x10B ? 96 : 112);
            uint clrRva = BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(ddOff + 14 * 8, 4));
            if (clrRva == 0) return null;
            int clrOff = RvaToOffset(pe, clrRva);
            uint metaRva = BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(clrOff + 8, 4));
            int metaOff = RvaToOffset(pe, metaRva);
            if (metaOff < 0 || Encoding.ASCII.GetString(pe, metaOff, 4) != "BSJB") return null;

            int verLen = (int)BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(metaOff + 12, 4));
            int pos = (metaOff + 16 + verLen + 3) & ~3;
            int numStreams = BinaryPrimitives.ReadUInt16LittleEndian(pe.AsSpan(pos + 2, 2));
            pos += 4;

            int strOff = -1, strSize = 0, tblOff = -1;
            for (int i = 0; i < numStreams; i++)
            {
                int sOff = (int)BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(pos, 4));
                int sSize = (int)BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(pos + 4, 4));
                pos += 8;
                int end = Array.IndexOf(pe, (byte)0, pos);
                string sName = Encoding.ASCII.GetString(pe, pos, end - pos);
                pos = (end + 1 + 3) & ~3;
                if (sName == "#Strings") { strOff = metaOff + sOff; strSize = sSize; }
                else if (sName == "#~" || sName == "#-") { tblOff = metaOff + sOff; }
            }
            if (strOff < 0 || tblOff < 0) return null;

            byte heapSizes = pe[tblOff + 6];
            int strIdxSize = (heapSizes & 0x01) != 0 ? 4 : 2;
            ulong validMask = BinaryPrimitives.ReadUInt64LittleEndian(pe.AsSpan(tblOff + 8, 8));
            if ((validMask & 1UL) == 0) return null;

            int p = tblOff + 24;
            for (int tid = 0; tid < 64; tid++)
            {
                if ((validMask & (1UL << tid)) != 0) p += 4;
            }
            int nameIdx = strIdxSize == 4
                ? (int)BinaryPrimitives.ReadUInt32LittleEndian(pe.AsSpan(p + 2, 4))
                : BinaryPrimitives.ReadUInt16LittleEndian(pe.AsSpan(p + 2, 2));
            int start = strOff + nameIdx;
            int nul = Array.IndexOf(pe, (byte)0, start, Math.Max(0, strOff + strSize - start));
            return nul > start ? Encoding.UTF8.GetString(pe, start, nul - start) : null;
        }
        catch
        {
            return null;
        }
    }

    private static string SanitizeName(string? raw, int idx)
    {
        string baseName = string.IsNullOrWhiteSpace(raw) ? $"assembly_{idx:03d}.dll" : Path.GetFileName(raw.Trim());
        if (!baseName.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) &&
            !baseName.EndsWith(".exe", StringComparison.OrdinalIgnoreCase))
            baseName += ".dll";
        return baseName;
    }
}
