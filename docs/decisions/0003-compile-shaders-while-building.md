# 0003: Compile the Windows shaders while building

- Status: Accepted
- Date: 2026-12-28

## Context

Compiling `windows/cat.hlsl` takes several seconds. The app used to do it at every start.

## Decision

A task in `windows/PetCursor.csproj` compiles the three parts of the shader (`vs`, `fs` and `pug`) with the compiler that is part of Windows, and embeds the results in the `.exe`.

## Consequences

- The app starts quickly.
- The Windows app can only be built on Windows, because the task calls `d3dcompiler_47.dll`.
- A build takes longer whenever the shader or the project file changes. Otherwise the compiled parts are used again.
