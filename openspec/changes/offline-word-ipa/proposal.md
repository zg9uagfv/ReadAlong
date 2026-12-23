# Offline word IPA and phoneme playback

## Problem

The word card can display an OpenEPD pronunciation when the online dictionary or curated phonics catalog does not provide one, but it cannot expose that offline pronunciation as individually playable phonemes. The existing phonics player already sequences IPA segments and highlights the active segment, but its catalog only contains a small set of manually reviewed words.

## Scope

- Keep the existing word-card layout and preserve manually curated entries as the first choice.
- For supported American OpenEPD entries without a curated phonics entry, split the IPA into phoneme-sized buttons and use the existing play, replay, stop, and highlight interactions.
- Play a bundled Phonicademy clip only when its manifest IPA label exactly matches the segment. Synthesize the exact IPA token when no clip exists.
- Keep the OpenEPD data attribution and Phonicademy app credit visible in About.

## Out of scope

- Grapheme-to-phoneme spelling alignment for every dictionary word.
- British phoneme playback from the American-only OpenEPD dataset.
- Claiming the candidate audio has passed human pronunciation or quality review.
- Changing the article reader layout or the curated rule catalog.

## Owner direction

The owner asked to connect single-phoneme playback and highlighting after the OpenEPD IPA fallback was added. This records that scope direction; implementation review, audio listening, and final owner gate remain pending.
