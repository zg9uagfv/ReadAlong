# Human listening checklist — offline-word-ipa

Status: **NOT DONE.** This checklist prepares the human listening review; it is
not a sign-off. Do not mark any item until a human has actually listened.

Date prepared: 2026-12-22 · Revised: 2026-12-22 (review round 2: B3/B4
override words, D2 four-word disclosure, 44-asset counts, ng clamp note) ·
Candidate: uncommitted worktree on `feat/add-word-phonics-coder` (baseline
`f3aeb33`).

How to use: build and run the app (Debug, macOS), select **American** accent,
and listen to each item. Mark ✅ / ❌ / ⚠️ per row. Anything ❌ goes back to the
coder with the row id.

## A. Runtime word checks (playback + segment highlighting)

Each row: tap the whole word (should sequence all segments), then tap each
segment chip (should play that segment only, with highlight following playback).

| # | Word | Route | Expected segments → source | Listen for |
| --- | --- | --- | --- | --- |
| A1 | `pin` | curated | p→p.wav, ɪ→i.wav, n→n.wav | all three recordings play; highlight sync |
| A2 | `read` | OpenEPD fallback /ɹˈiːd/ | ɹ→r.wav, iː→ee.wav, d→d.wav | ɹ reaches r.wav via equivalence table (was a dead asset before) |
| A3 | `listen` | OpenEPD fallback /lˈɪsən/ | l→l.wav, ɪ→i.wav, s→s.wav, **ə→system TTS**, n→n.wav | the schwa chip is the most common TTS fallback — judge if it is acceptable next to the recordings |
| A4 | `chair` | curated, `/er/` deliberately unmatched | ch→ch.wav, air→air.wav **via synthesisIPAUS /ɛɹ/** | the air segment must play air.wav, not fall through to TTS |
| A5 | `shop` | curated /ʃɑːp/ | sh→sh.wav, ɑː→o.wav, p→p.wav | ː-stripped equivalence reaches o.wav |
| A6 | `church` | curated /tʃɝtʃ/ | ch→ch.wav, ɝ→ur.wav, ch→ch.wav | ɝ reaches ur.wav (both ɹ-orthographies map here) |
| A7 | `she` | curated /ʃiː/ | sh→sh.wav, iː→ee.wav | ee.wav is /i/ (tree), distinct from i.wav /ɪ/ (ink) |

## B. Synthesis-mapping words (in-app TTS quality)

These words exercise the Apple synthesis mapping; recordings and TTS alternate,
so judge the seam as well as the TTS phonemes.

| # | Word | IPA (pinned source) | Mapping exercised | Listen for |
| --- | --- | --- | --- | --- |
| B1 | `others` | /ˈʌðɚz/ | `/ɚ/`→`əɹ` | the final r-coloured vowel is audible (before the fix Apple normalized ɚ to plain ə); ð→th-voiced.wav, z→z.wav recordings around it |
| B2 | `hours` | /ˈaʊɚz/ | `/ɚ/`→`əɹ` | same mapping after a diphthong; aʊ→ow.wav recording |
| B3 | `beautiful` | /ˈbjuːt̬əfəl/ (app-level validated override) | `/t̬/`→`ɾ` + `/ə/` TTS | the flap is audible (raw /t̬/ was near-silent, peak 0.035 vs /ɾ/ 0.172). Measured route: b→b.wav, j→y.wav, uː→oo.wav (ː-stripped), **TTS ɾ/ə**, f→f.wav, **TTS ə**, l→l.wav — judge both seams (oo.wav→TTS→f.wav and f.wav→TTS→l.wav). **Note:** `better`/`city` were the old B3/B4 picks but their OpenEPD IPA already contains /ɾ/, so they never exercised this mapping — replaced per review round 2; route text corrected per review round 3. |
| B4 | `uncomfortable` | /ʌnˈkʌmfɚt̬əbəl/ (app-level validated override) | `/ɚ/`→`əɹ` + `/t̬/`→`ɾ` + `/ə/` TTS | both mappings in one word: r-coloured vowel before the flap, flap itself audible. Measured route: ʌ→u.wav, n→n.wav, k→c.wav, ʌ→u.wav, m→m.wav, f→f.wav, **TTS ɚ→əɹ / ɾ / ə**, b→b.wav, **TTS ə**, l→l.wav — judge the two TTS seams flanked by f.wav/b.wav and b.wav/l.wav. |
| B5 | `about` | /əbˈaʊt/ | bare `/ə/` | initial schwa — the highest-frequency fallback token in the dataset |

## C. The 44 bundled recordings

All files: `ReadAlong/PhonicsAudio/*.wav` (mono Int16 WAV, trimmed from
Phonicademy MP3s; provenance in `phonicademy-trim-provenance.tsv`). Source page
for each is in `phonicademy-manifest.tsv`. Round 2 removed the four unreachable
composite recordings (`nk/qu/u-e/x` — the strict tokenizer never emits `/ŋk/`,
`/kw/`, `/ju/`, `/ks/` as single tokens, so no dictionary query can reach
them); their raw MP3s remain in the audio-candidate audit directory. See
design.md for the removal rationale.

For every row: the recording must contain exactly **one** clean occurrence of
the phoneme, with no clipped onset/offset consonant, no leftover second burst,
and acceptable noise level.

### C.1 Single-burst sources (32 files) — plain listen-through

s /s/ · a /æ/ · i /ɪ/ · n /n/ · m /m/ · o /ɑ/ · e /ɛ/ · u /ʌ/ · r /r/ · f /f/ · l /l/ · v /v/ · z /z/ · sh /ʃ/ · th /θ/ · th-voiced /ð/ · ai /eɪ/ · ee /i/ · igh /aɪ/ · oa /oʊ/ · oo /u/ · oo-book /ʊ/ · ar /ɑr/ · or /ɔr/ · ur /ɝ/ · ow /aʊ/ · oi /ɔɪ/ · aw /ɔ/ · ear /ɪr/ · air /ɛr/ · ure /jʊr/ · zh /ʒ/

### C.2 Multi-burst trims (12 files) — check the cut specifically

These sources contained repeated bursts; the trim keeps one occurrence. Listen
for: first consonant not clipped, no mid-word second burst, natural release.

| File | Phoneme | Bursts in source | Kept |
| --- | --- | --- | --- |
| t.wav | /t/ | 3 | 1 |
| p.wav | /p/ | 3 | 1 |
| d.wav | /d/ | 3 | 1 |
| g.wav | /g/ | 3 | 1 |
| c.wav | /k/ | 3 | 1 |
| h.wav | /h/ | 3 | 1 |
| b.wav | /b/ | 3 | 1 |
| j.wav | /dʒ/ | 3 | 1 |
| w.wav | /w/ | 3 | 1 |
| y.wav | /j/ | 3 | 1 |
| ch.wav | /tʃ/ | 3 | 1 |
| ng.wav | /ŋ/ | 2 | 1 — **round-2 re-trim:** the old cut's post-roll reached exactly the second "ŋ" onset (tail peak 0.0558, audible second attack); the kept window is now clamped to the silent gap (0.060–0.374 s) with a 10 ms fade. Verify: single clean "ŋ", no click at the end, no second attack. |

### C.3 Special cases

| # | Item | What to verify |
| --- | --- | --- |
| C3.1 | n.wav /n/ | source is a **sustained nasal** — burst detector found 0 bursts, file kept whole. Verify it does not sound truncated at either end. |
| C3.2 | i.wav /ɪ/ vs ee.wav /i/ | must remain clearly distinct (ink vs tree); they are different recordings, not aliases. |
| C3.3 | oo-book.wav /ʊ/ vs oo.wav /u/ | must remain clearly distinct (book vs moon). |
| C3.4 | c.wav /k/ | `k.mp3` was byte-identical to `c.mp3` and removed from the bundle; c.wav must be the only /k/ recording. |
| C3.5 | r.wav /r/ | previously a dead asset (no /r/ key ever matched); now reachable via ɹ→r equivalence. Verify /r/ and /ɹ/ words both play it. |

## D. App-level checks

| # | Item | Verify |
| --- | --- | --- |
| D1 | About page credits | OpenEPD (CC BY-SA 4.0) and Phonicademy credits visible; Phonicademy materials **not** marked human-reviewed. |
| D2 | About page override disclosure | The **four** app-level validated IPA overrides are disclosed bilingually: `read` /ɹˈiːd/, `beautiful` /ˈbjuːt̬əfəl/, `playground` /ˈpleɪɡɹaʊnd/, `uncomfortable` /ʌnˈkʌmfɚt̬əbəl/ (the `chair /er/→/ɛɹ/` synthesis fallback is a separate, in-code mapping — not one of the four dictionary overrides). |
| D3 | UK isolation | Switching to British accent must NOT route to any US recording; UK diphthongs (`əʊ`/`eə`) synthesize via TTS, never split into two chips. |

## Sign-off

- [ ] Human listening review completed by: ________ date: ________
- Owner final review: pending (see review.md).

---

## 2026-12-23 — Browser listening pass recorded (partial; NOT a sign-off)

Owner ran a browser-based listening pass with `readalong-ipa-listening-webui`.
Raw export preserved at
`listening-review-2026-12-23T15-30-56.json` in this directory (SHA-256
`248f53b5027606a03adb113a1cc011bb5d155bdb321a058c04d248c73a00916c`); its
`audioSource` is the packaged `.app` `PhonicsAudio` bundle
(`/private/tmp/readalong-ipa-final-derived/sym/Debug/ReadAlong.app/…`,
manifest/provenance byte-identical to this repo). Validated this session
against `phonicademy-manifest.tsv`: 44/44 names, graphemes, IPAs and keywords
match, and every `.app` WAV's bytes + SHA-256 re-verified — 0 mismatches.

Results as recorded in the export:

- C-section recordings: **43 ok, 1 unsure, 0 issue**. The unsure is `r.wav`
  (/r/, "run", empty note) — it remains **pending/unsure, not closed**.
- 13 words marked ok in the browser: `pin`, `read`, `listen`, `chair`,
  `shop`, `church`, `she`, `beautiful`, `uncomfortable`, `stinky`, `dig`,
  `playground`, `traditionally`.

Still open — this record signs off nothing:

- No row above is marked. Browser playback is audio review only (the export's
  own note: 最终验收以应用内实测为准); the in-app TTS seam judgments (section
  B) were **skipped**.
- Section A runtime playback/highlight checks and section D app-level checks
  were **not run** in the real app; runtime acceptance remains 未签收.
- The Sign-off checkboxes above remain unchecked; `r.wav` stays pending.
