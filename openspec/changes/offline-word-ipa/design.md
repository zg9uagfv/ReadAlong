# Design

## Entry shape and ownership

The dictionary owns the whole-word IPA. `IPAPhonemeTokenizer` converts only recognized American English IPA symbols into an ordered token list; it fails closed on an unknown symbol instead of guessing one character per phoneme. `WordDetailView` creates a fallback `PhonicsEntry` only when no curated catalog entry exists. IPA buttons use their IPA token as their visible and accessible label because the data does not provide a reviewed letter-to-sound alignment.

Each `PhonicsSegment` retains its displayed IPA, synthesis IPA, and optional exact-match recording resource. The existing `WordPhonicsPlayer` owns sequence position and highlighting. It plays a local recording when the segment IPA matches a Phonicademy manifest row under the explicit equivalence normalization below; otherwise it synthesizes the exact IPA token. A missing `/ə/` clip therefore stays an exact IPA synthesis request and never maps to another vowel.

## Recording lookup equivalence (no approximation)

Queries arrive in OpenEPD orthography (`ɹ`, `ː`, `ɡ`, `ɜɹ`/`ɝ`); the Phonicademy
manifest archives recordings by phoneme in r-less US orthography (`/ɑr/`, `/ɝ/`).
Both sides are normalized through one explicit table before comparison
(`PhonicademyAudioCatalog.canonicalIPAToken`):

- `ː` length mark: the same phoneme, long/short marked; recordings are filed per
  phoneme, so the mark is removed on both sides.
- `ɡ` (U+0261) → `g`: the manifest uses ASCII orthography.
- `ɹ` → `r`: the manifest's r-controlled vowels use r-less orthography.
- `ɜr` → `ɝ`: after `ɜɹ`→`ɜr`, the r-colored vowel merges to the US `ɝ` row.

This is notation equivalence for the same phoneme, not phoneme approximation:
`/ə/` has no recording and must never resolve to `/ʌ/` or any other vowel;
`/ɪ/` (ink) and `/i/` (tree) must stay distinct rows. The curated `chair` spec
keeps its teaching IPA (`/er/` for display) and reaches the `air` recording via
its `synthesisIPAUS` `/ɛɹ/`; the lookup tries `ipaUS` first, then
`synthesisIPAUS`, so a spec whose primary key has no row still finds its
recording without weakening the table.

## Unreachable composite recordings were removed from the bundle

Review round 2 removed the four composite recordings `nk.wav` (`/ŋk/`),
`qu.wav` (`/kw/`), `u-e.wav` (`/ju/`), and `x.wav` (`/ks/`) from
`ReadAlong/PhonicsAudio` (48 → 44 WAVs). Reasons, in order of weight:

1. **They are unreachable.** The strict US tokenizer never emits these as a
   single token — it splits `/ks/`→`k`+`s`, `/ŋk/`→`ŋ`+`k`, `/kw/`→`k`+`w`,
   `/ju/`→`j`+`u` — so no dictionary query over all 281,502 OpenEPD entries can
   ever match their manifest rows. The round-1 dead-asset scan had already
   isolated exactly these four as the remaining dead assets.
2. **`qu.wav` was additionally corrupted by merge-splitting.** The 130 ms gap
   between the `/k/` and `/w/` halves of `/kw/` exceeded `mergeMs=120`, so the
   burst detector treated them as separate occurrences and the trim kept only
   the `/k/` half (0.075–0.394 s, pure `/k/`); the `/w/` was silently lost.
   Repairing it would have meant keeping a dead asset, so removal covers both.
3. **Nothing is lost.** The raw originals stay byte-identical in the audit
   directory `openspec/changes/add-word-phonics/audio-candidate/phonicademy/`;
   the generator (`PhonicsAudioTrim.swift`) skips them through an explicit
   `excludedSources` list with per-file reasons, so regeneration deterministically
   reproduces the 44-WAV bundle, manifest, and provenance TSV.

`ure.wav` (`/jʊr/`, 509 dictionary hits) stays: it is reachable and its source
is a single burst.

## Post-vocalic ɹ merging is intentional

`multiSymbolPhones` merges `ɑɹ ɔɹ ɜɹ ɛɹ ɪɹ ʊɹ` (and their r-less spellings)
unconditionally when `ɹ` follows a vowel. This is a deliberate product decision,
not an oversight: US phonemics treats post-vocalic `r` as part of the
r-colored vowel, and the merge matches US syllable structure — `very`
`/vˈɛɹi/` → `ve-rry` (`ɛɹ` is syllable-final), `forest` `/fˈɔɹəst/` →
`fo-rest`, `car`/`bird` r-controlled nuclei. A pedagogical alternative
(splitting intervocalic `ɹ` into a syllable-onset `/ɹ/` chip, `ve-ry`) was
considered and rejected for v1: it would fragment the same r-colored vowel into
two chips across `car` vs `very` contexts and double the chip count for common
words. If teaching guidance later requires the split, change the tokenizer
table only — the catalog equivalence (`ɜɹ`↔`ɝ`) and the manifest are
unaffected.

## Override layer and stress notation

`validatedAmericanIPA` (in `OfflinePronunciationDictionary`) is a small
app-side override for four audited words — `read`, `beautiful`, `playground`,
`uncomfortable` — checked against Cambridge US on 2026-12-21
(`ipa-audit.md`). It exists because the OpenEPD preferred values for these
words carried defects the audit corrected (missing length mark, unsupported
secondary stress, a reduced variant that dropped phones). The override lives in
code; the bundled `openepd.json` itself is byte-for-byte unmodified.

Stress-mark placement in the table follows each word's data-layer source:
`read` keeps OpenEPD/Misaki placement (`ɹˈiːd`, mark before the stressed
nucleus; the audit only added the length mark), while `beautiful`,
`playground`, and `uncomfortable` use Cambridge placement (`ˈ` before the
syllable). The tokenizer and the catalog treat `ˈ` positionally identically, so
the mixed convention affects display only, never tokenization or recording
lookup. `read` remains a known homograph ambiguity (present vs past): the
click-word UI has no sentence-level tense disambiguation, and the past-tense
`/ɹɛd/` is reachable only through sources that list it; this is recorded in
`ipa-audit.md` and stays visible there until a disambiguation UX exists.

## Compatibility

- Curated entries retain priority and their segment spelling, rules, and sequence.
- Existing stop, word-card ownership, voice selection, and final whole-word playback continue through the current player.
- OpenEPD remains US-only. UK requests do not use US recordings or dictionary entries.
- The compact chips and phonics control reuse the existing word-card UI.

## Data and licensing

OpenEPD remains byte-for-byte pinned under CC BY-SA 4.0. Phonicademy audio is bundled as an app resource under its Free Personal & Commercial License v2.1, with the required in-app credit. The bundled files are the canonical trimmed WAVs (mono Int16, no re-encode): each multi-burst source MP3 is cut to a single occurrence of the phoneme without clipping onsets, per-file provenance (source SHA-256, kept window, burst evidence) is recorded in `PhonicademyAudio/phonicademy-trim-provenance.tsv`, and the raw original MP3s remain byte-identical in the audit directory `openspec/changes/add-word-phonics/audio-candidate/phonicademy/`. The byte-identical duplicate `k.mp3` (same `/k/` recording as `c.mp3`) was removed from the bundle, and review round 2 removed the four unreachable composite recordings (see the section above). When a trim's release tail would reach the next occurrence's onset (only `ng.wav` in this bundle), the kept window is clamped into the silent gap before that onset and the final 10 ms are faded out (review round 2, Act On 3). The standalone candidate directory remains an audit copy, not a separately distributed pack. Audio correctness remains subject to human listening review.
