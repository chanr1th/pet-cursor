# 0002: Build the Windows app on .NET Framework 4.8

- Status: Accepted
- Date: 2026-12-25 (first Windows version)

## Context

The app should be one small file that people can open without installing anything. A comment in `windows/PetCursor.csproj` gives the reason: .NET Framework 4.8 is part of Windows 10 and 11.

## Decision

The app targets `net48` and uses no outside packages. Sounds, languages and shaders are embedded in the `.exe`. Windows itself is called directly, in `windows/Native.cs` and `windows/Renderer.cs`.

## Consequences

- There is nothing to install, and the download stays small.
- Newer .NET features and libraries are not available, only the newer C# language.
- Direct3D and Direct2D are called through function pointers, which is harder to read than a wrapper package.
