# 0004: Keep one JSON file for each language, shared by both apps

- Status: Accepted
- Date: 2026-12-26

## Context

Both apps show the same texts, and people who don't write code should be able to add a language.

## Decision

Every language is one file in `Languages/` that holds only text. Both apps ship the same files. A key can end in `.mac` or `.windows` where the words must differ. Files that people add are not trusted: wrong kinds, very long texts and lines that lose a `{word}` are left out.

## Consequences

- A text is translated once for both systems.
- A new text needs a key in every shipped language, or the logic tests fail.
- A line that is missing or wrong in an added file is shown in English.
