# Compiles the CRT-terminal shaders the way Windows Terminal does (D3DCompileFromFile, entry point
# "main"), but stricter: warnings count as errors. Prints the compiler's messages and exits with 1
# if a shader does not compile.
#
#   .\tools\Test-Shader.ps1                 every src\*.hlsl
#   .\tools\Test-Shader.ps1 src\x.hlsl      one shader
param([string[]]$Path)
$ErrorActionPreference = 'Stop'

if (-not ('CrtTerminal.ShaderCompiler' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace CrtTerminal {
    [ComImport, Guid("8BA5FB08-5195-40e2-AC58-0D989C3A0102"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface ID3DBlob {
        [PreserveSig] IntPtr GetBufferPointer();
        [PreserveSig] UIntPtr GetBufferSize();
    }
    public static class ShaderCompiler {
        [DllImport("d3dcompiler_47.dll", CharSet = CharSet.Unicode)]
        static extern int D3DCompileFromFile(string file, IntPtr defines, IntPtr include,
            [MarshalAs(UnmanagedType.LPStr)] string entry, [MarshalAs(UnmanagedType.LPStr)] string target,
            uint flags1, uint flags2, out ID3DBlob code, out ID3DBlob errors);

        const uint StrictnessWarningsAsErrorsOptimized = 0x800 | 0x40000 | 0x8000;
        static readonly IntPtr StandardFileInclude = new IntPtr(1);

        public static string Compile(string file, string target, out int size) {
            ID3DBlob code, errors;
            int hr = D3DCompileFromFile(file, IntPtr.Zero, StandardFileInclude, "main", target,
                StrictnessWarningsAsErrorsOptimized, 0, out code, out errors);
            size = code != null ? (int)code.GetBufferSize().ToUInt64() : 0;
            string messages = errors != null ? Marshal.PtrToStringAnsi(errors.GetBufferPointer()) : null;
            if (hr < 0 && string.IsNullOrEmpty(messages)) messages = string.Format("D3DCompileFromFile failed: 0x{0:X8}", hr);
            return hr < 0 ? messages : (messages ?? "");
        }
    }
}
'@
}

$root = Split-Path $PSScriptRoot -Parent
if (-not $Path) { $Path = Get-ChildItem (Join-Path $root 'src') -Filter *.hlsl | ForEach-Object FullName }

$failed = $false
foreach ($file in $Path) {
    $full = (Resolve-Path $file).Path
    foreach ($target in 'ps_4_0', 'ps_5_0') {
        $size = 0
        $messages = [CrtTerminal.ShaderCompiler]::Compile($full, $target, [ref]$size)
        if ($size -gt 0) {
            "ok    $target  $(Split-Path $full -Leaf)  ($size bytes)"
        } else {
            $failed = $true
            "FAIL  $target  $(Split-Path $full -Leaf)"
        }
        if ($messages) { $messages.TrimEnd() }
    }
}
if ($failed) { exit 1 }
