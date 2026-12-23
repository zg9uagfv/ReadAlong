# Tasks

- [x] Bundle the pinned OpenEPD dataset and use it as a US pronunciation fallback.
- [x] Add IPA tokenization that handles stress, affricates, diphthongs, length marks (single-symbol vowels, at most once), and fails closed on unknown/malformed symbols — including syllabic combining marks like `n̩` (round 2 wording fix: the first draft claimed syllabic-consonant handling, but the shipped implementation rejects them).
- [x] Expose the fallback IPA as compact individual phoneme buttons when no curated word entry exists.
- [x] Route exact Phonicademy manifest matches to local clips; route missing matches such as `/ə/` to exact-token system IPA synthesis.
- [x] Reuse the existing playback sequence and active-highlight state.
- [x] Record source attribution and provide deterministic Swift checks for tokens and recording lookup.
- [x] Run a clean macOS build and inspect the packaged OpenEPD, manifest, and audio resources. (BUILD SUCCEEDED 2026-12-22; 44/44 manifest rows verified against disk — round-2 bundle; raw originals preserved — see review.md 验证.)

## Act On fixes (agy review 2026-12-22) — evidence in review.md

- [x] 1. Explicit canonical IPA-equivalence table on manifest and query sides; no approximate `/ə/`; `chair` reaches `air.wav` via `synthesisIPAUS /ɛɹ/`; `k.mp3` dedupe. (playback smoke 40/40)
- [x] 2. Display vs synthesis IPA split: `/ɚ/`→`əɹ`, `/t̬/`→`ɾ` verified by PCM probe; `/ʔ/`/`ᵻ/` fail closed. (AppleSpeechSynthProbe-results.txt)
- [x] 3. Multi-burst MP3s trimmed to one occurrence without clipping consonants; provenance TSV; license credit kept. (burst scan + manifest verification)
- [x] 4. Strict US tokenizer: fail closed on malformed/foreign symbols; single `jˈʊɹ` stress merge; UK `əʊ`/`eə` rejected; coverage 98.88% with exact reject classification. (coverage + OfflineIPARejectClassify)
- [x] 5. Async dictionary load: shared detached decode, stale-result guard, no main-thread JSON. (dictionary smoke 16/16)
- [x] 6. Curly apostrophe `’`/`‘` → `'` normalization in `OfflinePronunciationDictionary.lookup`. (3 apostrophe smoke checks)
- [x] Consider 1–4 from the same review: design.md rationale, About-page override disclosure, delegate isolation + voice-gate fix, smoke default path. (see review.md)

## Second review (agy recheck 2026-12-22) — round-2 fixes, evidence in review.md

Act On 1/2/4/5/6 PASS with findings; Act On 3 FAIL. All findings fixed:

- [x] Act On 3 (blocker): `ng.wav` re-trimmed — kept window clamped into the silent gap before the second "ŋ" onset (0.060–0.374 s) with a 10 ms fade; tail peak 0.0558 → 0.0018, single burst confirmed. Four unreachable composites (`nk/qu/u-e/x`) removed from the bundle (48 → 44 WAVs; raw MP3s kept; rationale in design.md); `qu.wav`'s lost `/w/` covered by the same removal.
- [x] Act On 1 noted: manifest pre-parsed into `[String: String]` (`PhonicademyAudioCatalog.manifestIndex`); design.md composite rationale added (the stale "kept + documented" claim in review.md round 1 is superseded by this record).
- [x] Act On 2 doc fix: checklist B3/B4 now use the override words `beautiful`/`uncomfortable` (old picks `better`/`city` contain /ɾ/ in OpenEPD and never exercise the `/t̬/→ɾ` mapping); D2 corrected to the four app-level overrides.
- [x] Act On 4 edge fixes: j-merge bounds expression `index + 2 + $0.count` (was `index + 1`, masked by the outer check); `ː` restricted to a single-symbol vowel, at most once (`pː`/`aːː` fail closed); bare `/e/` fails closed in synthesis (Samantha renders it byte-identically to `/ɝ/`); `wikitron` typo fixed.
- [x] Act On 5 improvements: UK mode never touches the 28.97 MB decode (`.task(id:)` includes accent; `lookupBundled` returns nil before task access); async `lookupBundled` tests added (dictionary smoke 16 → 19).
- [x] Packaged-audio test gap: `OfflinePackagedAudioManifest.swift` validates the shipped WAV bundle (schema, canonical-key uniqueness, bytes + SHA-256, no extra/missing files) against repo and `.app` copies — ALL PASS at 44 rows.
- [x] Round-2 verification: playback smoke 50/50, dictionary smoke 19/19, coverage 278,346/281,502 unchanged, reject classifier 3,156 unchanged, dataset validator 33/33, clean build SUCCEEDED in the coder tree with the 44-WAV bundle shipped inside the `.app`.

## Third review (agy round 3, 2026-12-22) — round-3 fixes, evidence in review.md

Technical audio/edge fixes all PASS; overall verdict FAIL solely on human gates
(listening sign-off + runtime acceptance + 人审①②③ — none of which automation
can close). All round-3 technical findings fixed:

- [x] Act On 2 (checklist): B3 `beautiful` route corrected to the measured
  b/y/oo/f/l recordings + TTS ɾ/ə/ə (old text wrongly claimed ee/w recordings
  and TTS f/l); B4 `uncomfortable` seam described precisely (f.wav→TTS→b.wav,
  b.wav→TTS→l.wav). Comment fixed to 79 words / 83 occurrences; `/eː/` added
  to synthesis fail-closed (same `/ɝ/` misrender, sha 28d1084e7e74; ː occurs
  0 times in preferred entries, no coverage impact).
- [x] Act On 4 edge: `aˈː` fail-closed via stress-skip flag (`ː` attaches only
  to an adjacent single-symbol vowel with no intervening stress mark);
  `aɪː`/`ˈaː` smoke controls added; reject classifier given a secondary
  reason-key sort (two runs byte-identical, counts unchanged at 3,156).
- [x] Act On 5 test strength: async UK check moved **before** the first US
  query with the resource absent (stale copy deleted, 50 ms race window, then
  dataset staged, US must decode) — a mis-guarded UK call would cache a nil
  decode and fail the US check, so the test now genuinely proves UK never
  initializes `bundledTask`. README `cp` step removed (test self-manages).
- [x] Docs: review.md `ng/` composite typo removed (ng was re-trimmed, not
  removed); tasks.md `48/48` → `44/44`.
- [x] Chip coverage reported (new `OfflineChipCoverage.swift`): 278,267 /
  281,502 entries (98.85%) are chip-generatable; exactly 79 words blocked by
  bare `/e/`, 0 by other unmappable symbols; TTS-fallback phones counted.
  Matches the reviewer's independent measurement exactly.
- [x] Round-3 verification: playback smoke 55/55, dictionary smoke 19/19
  (restructured), coverage 278,346/281,502 unchanged, reject classification
  3,156 deterministic, dataset validator 33/33, repo bundle manifest ALL
  PASS, clean build + `.app` bundle validation at
  `/private/tmp/readalong-ipa-final-derived` (results in review.md).

## Remaining gates

All remaining gates are human/process gates — nothing technical is left open:

- [ ] Human runtime acceptance: run the built app, verify `pin`/`read`/`listen`
  playback + segment highlighting, complete listening checklist A–D (44 WAVs
  incl. `ng.wav`/`n.wav`, About page, UK isolation), owner sign-off recorded.
  (checklist prepared and corrected through round 3: `listening-checklist.md`)
- [ ] 人审① (business semantics/spec), 人审② (revised test-baseline freeze +
  SHA record), 人审③ (final diff before sync/archive) — all 待审.
- [ ] Independent read-only re-review of the round-3 fixes (round 3 cleared
  the technical items; the round-3 fixes themselves are not yet re-confirmed).
- [ ] Complete final owner review after runtime and audio review.
