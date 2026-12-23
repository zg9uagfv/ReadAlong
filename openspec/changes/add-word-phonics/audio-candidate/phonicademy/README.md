# Phonicademy audio candidate and integrated playback subset

This directory contains the 49 MP3 recordings exposed by Phonicademy’s public phoneme pages. The source page describes the collection as 44 American English phonemes / letter sounds; several extra files represent spellings or composite sounds such as `c`, `x`, `qu`, and `nk`. See `manifest.tsv` for the recorded grapheme, IPA label, example keyword, source page, size, and SHA-256 for every file.

## Source and license

- Sound index: https://phonicademy.com/phonemes
- Audio terms: https://phonicademy.com/audio-license (Free Personal & Commercial License v2.1, page last updated 2026-11-05)
- Required credit if used in an app: `Phonics sounds: Phonicademy (phonicademy.com)`
- The license permits incorporation into an app and audio modification, but forbids redistributing the files as a standalone audio pack or making them independently extractable. It also forbids AI/model training use without separate written permission.

The 49-file candidate is now copied into the ReadAlong app resource folder for playback when a token has an exact IPA-label match. It is not shipped as a separate downloadable audio pack. The recordings are not institutionally authored; their IPA labels, accent suitability, audibility, and teaching quality still need human listening review. The app uses these recordings for US playback only. Tokens without an exact manifest match use system synthesis with the exact IPA token; no substitute recording is used.

Downloaded from the public audio URLs embedded in each phoneme page; no email form was submitted.
