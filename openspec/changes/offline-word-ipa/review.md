# Review and verification record

Continuation record in the L2/L3 five-item format (`docs/agents/workflow.md` §6).
Updated 2026-12-22 after implementing fixes for all six Act On items from the
independent agy review of this candidate; the second review round
(`readalong-ipa-agy-recheck-20261222.log`) and its fixes are recorded at the
bottom of this file.

## Round 1 — first agy review (six Act On items)

## 范围 (Scope)

- Change: `offline-word-ipa`, branch `feat/add-word-phonics-coder`, baseline
  `f3aeb33`.
- Specs: `proposal.md`, `design.md` (recording-lookup equivalence table,
  post-vocalic ɹ merge decision, `validatedAmericanIPA` override layer,
  WAV/provenance licensing). Tasks: `tasks.md`.
- Tests and evidence tooling: `test-candidate/` (README.md lists every command;
  results recorded inline).
- Review input: `/private/tmp/readalong-ipa-agy-review-20261222.log` — six
  Act On items plus Consider items 1–4.
- Human listening checklist: `listening-checklist.md` — prepared, NOT executed.

## 状态 (Status)

- Phase: Act On fixes implemented; all programmatic checks green; macOS Debug
  build succeeded; nothing committed.
- Next: human runtime listening (checklist sections A–D) → independent
  re-review of the fixed candidate → owner final review.
- Remaining: runtime playback/highlight checks for `pin`/`read`/`listen` not
  run (needs app run plus human ears); human sign-off pending — no approvals
  invented.
- Blockers: none.

## 候选 (Candidate)

- No commit. HEAD = baseline `f3aeb3383fdeefdfc82a9eae45d32727d458f9dc`; all
  work is uncommitted in this worktree.
- Modified tracked files: `ReadAlong.xcodeproj/project.pbxproj`,
  `ReadAlong/DictionaryService.swift`, `ReadAlong/PreferencesView.swift`,
  `ReadAlong/WordDetailView.swift`, `ReadAlong/WordPhonics.swift`.
- New untracked: `ReadAlong/OfflineIPAPlayback.swift`,
  `ReadAlong/OfflinePronunciationDictionary.swift`, `ReadAlong/PhonicsAudio/`
  (48 trimmed WAVs + 7-column manifest + 11-column trim-provenance TSV),
  `ReadAlong/openepd.json`, `openspec/changes/offline-word-ipa/`,
  `openspec/changes/add-word-phonics/audio-candidate/` (raw original MP3s,
  SHAs verified, preserved byte-identical), `phonics_guide.md`.
- Pinned data SHA-256: `openepd.json`
  `0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c`.
  Manifest `bytes`+`sha256` verified against disk for all 48 bundled rows.

## 验证 (Verification)

All commands from the repo root, 2026-12-22, exit code 0 unless noted.

| Check | Command (see test-candidate/README.md for full form) | Result |
| --- | --- | --- |
| Playback smoke | `smoke-playback` | 40/40 passed (strict tokenizer, fail-closed rejection, `jˈʊɹ` merge, synthesis mapping, catalog equivalence incl. `/er/`→nil so chair reaches `air` via `/ɛɹ/`) |
| Dictionary smoke | `smoke-dict ReadAlong/openepd.json` | 16/16 passed (source priority, audited overrides, UK isolation, curly-apostrophe normalization) |
| Coverage | `coverage ReadAlong/openepd.json` | 278,346 / 281,502 tokenized (98.88%); `pin`/`read`/`listen` tokenize |
| Reject classification | `reject-classify ReadAlong/openepd.json` | 3,156 unsupported = 1,523 `ɒ` + 1,003 UK `əʊ`/`eə` + 416 `ʔ` + 214 wikipron-only; rows sum exactly; evidence `test-candidate/OfflineIPARejectClassify-results.txt` |
| Build | `xcodebuild -target ReadAlong -configuration Debug …` | BUILD SUCCEEDED (includes final About-page edit) |
| Audio assets | manifest sha256 vs disk; burst scan | 48/48 rows match; every output exactly 1 burst except `n.wav` (sustained nasal, 0 bursts, kept whole — documented); `k.mp3` removed (byte-identical to `c.mp3`); raw originals preserved |
| Synthesis PCM probe | `AppleSpeechSynthProbe.swift` (CoreAudio process tap, macOS 27.2.1) | `/ə/`≡`/ɚ/` content-identical (≈17.3k frames, peak ≈0.544) and both ≠ `/əɹ/` (≈13.3k frames, peak 0.629); `/ɾ/` audible (peak 0.173) vs `/t̬/` near-silent (peak 0.035); `/ʔ/`+`/ᵻ/` 100% silent. Evidence `test-candidate/AppleSpeechSynthProbe-results.txt`. Caveat: synthesizer not bit-reproducible across runs on this OS, so equivalence is reported via alignment-invariant frames+peak, not a raw byte hash |

### Act On items → fixes → evidence

1. **Explicit IPA-equivalence table (no approximation)** — `canonicalIPAToken`
   applied to both manifest and query sides (`OfflineIPAPlayback.swift`);
   `chair` curated so `/er/` stays unmatchable and its `synthesisIPAUS /ɛɹ/`
   reaches `air.wav` (smoke assertion, `/er/`→nil asserted); unused composites
   kept + documented *(round-2 correction: this record's "kept + documented"
   claim was wrong — design.md did not document the retention, and round 2
   removed the four composites from the bundle entirely; see round-2 section
   and design.md)*; `k.mp3` dedupe. → playback smoke 40/40; manifest verified.
2. **Display vs synthesis IPA split** — `AppleSpeechIPAMapping`: `/ɚ/`→`əɹ`,
   `/t̬/`→`ɾ`, fail-closed `/ʔ/`/`ᵻ/`; whole-word keeps stress. → PCM probe
   above + smoke checks.
3. **Multi-burst trim** — 15 multi-burst MP3s trimmed to one occurrence
   (hand-rolled RIFF/WAVE writer, mono Int16, no converter re-encode);
   per-file provenance TSV; license credit retained (About + design.md). →
   burst scan + manifest verification above.
4. **Strict US tokenizer** — fail-closed on malformed/foreign symbols; single
   `j`+stress+`ʊɹ/ʊr` stress merge (372 words) without merging `ɔˈɪ`
   (sawicki); UK `əʊ`/`eə` rejected whole; honest coverage 98.88% with exact
   rejection classification. → coverage + classifier + smoke.
5. **Async dictionary load** — shared `Task.detached` decode (28.97 MB,
   ~1.05 s), stale-result guard keyed by word, no main-thread JSON decode. →
   dictionary smoke 16/16; code review of `WordDetailView.task(id:)`.
6. **Curly apostrophe** — `’`/`‘` normalized to `'` in
   `OfflinePronunciationDictionary.lookup`. → 3 apostrophe smoke checks
   (dataset itself has 0 curly keys; `don't` present).

### Consider items (from the same review)

1. Equivalence-table rationale documented in `design.md` (notation equivalence,
   not approximation). 2. About page discloses the app-level IPA override
   bilingually (`PreferencesView.swift`). 3. Playback delegate isolated via
   `SendableAudioPlayerBox`; unconditional voice gate removed — local
   recordings play without a system voice, only synthesis fails when voice is
   nil. 4. Smoke default manifest path updated to
   `ReadAlong/PhonicsAudio/phonicademy-manifest.tsv`.

### Not executed / unverified

- Runtime playback + segment highlighting for `pin`/`read`/`listen`: not run;
  requires the built app and human listening. Checklist prepared
  (`listening-checklist.md`, sections A–D).
- Human listening and owner sign-off: pending by design.

## 审查与审批 (Review and approvals)

- 人审① (business semantics/spec): owner direction recorded in `proposal.md`;
  owner authorized fixing the six Act On items and the wrong smoke assertion
  in this work session. Formal ① review of the full spec: 待审.
- 人审② (test freeze): 待审. Test files were revised this session under the
  owner's fix authorization (new strict-tokenizer assertions, `/er/`→nil
  assertion, apostrophe checks); no formal freeze/SHA record exists yet.
- 人审③ (final diff): 待审, stage not reached.
- Independent review: first agy round completed 2026-12-22 (log above) with six
  Act On findings; all six implemented and verified above. Re-review of the
  fixed candidate: 待进行 — Act On items are not considered cleared until
  re-confirmed by the reviewer.
- Git: no commit, no push, no PR, no sync/archive. Working tree intentionally
  left uncommitted per owner instruction.

---

## Round 2 — second agy review (recheck) and its fixes

Review input: `/private/tmp/readalong-ipa-agy-recheck-20261222.log` — Act On
1/2/4/5/6 **PASS** (each with findings that must be fixed), Act On 3 **FAIL**
(blocking). All findings below were fixed in this session; the fixes are not
yet independently re-reviewed.

### 范围 (Scope)

- Same change and worktree; no commit. Round-2 edits touch:
  `ReadAlong/OfflineIPAPlayback.swift`, `ReadAlong/WordDetailView.swift`,
  `ReadAlong/OfflinePronunciationDictionary.swift`,
  `ReadAlong/PhonicsAudio/` (regenerated 44-WAV bundle + both TSVs),
  `test-candidate/PhonicsAudioTrim.swift`, `test-candidate/OfflineIPARejectClassify.swift`,
  `test-candidate/OfflineIPAPlaybackSmoke.swift`,
  `test-candidate/OfflinePronunciationDictionarySmoke.swift`,
  new `test-candidate/OfflinePackagedAudioManifest.swift`, and the
  `offline-word-ipa` docs (`design.md`, `tasks.md`, `review.md`,
  `listening-checklist.md`, `test-candidate/README.md`).
- Raw originals in `add-word-phonics/audio-candidate/phonicademy/` untouched
  (49 MP3s + manifest, byte-identical).

### 状态 (Status)

- Phase: round-2 fixes implemented; all programmatic checks green; clean macOS
  Debug build succeeded **in this coder tree** (the `ReadAlong/Models/` folder
  reference resolves; the earlier detached-worktree build failure was the
  missing gitignored Models dir, not a code defect). Nothing committed.
- Next: human runtime listening (checklist A–D, revised for round 2) →
  independent re-review of the round-2 fixes → owner final review.
- Remaining: human sign-off pending — automated checks are not presented as
  human review.
- Blockers: none.

### 候选 (Candidate)

- No commit. HEAD = baseline `f3aeb33`; all work uncommitted.
- Audio bundle now **44 WAVs** (was 48): `nk/qu/u-e/x` composites removed —
  specifically `nk.wav`, `qu.wav`, `u-e.wav`, `x.wav` dropped as unreachable
  composites; `k.mp3` already deduped in round 1. `ng.wav` re-trimmed with the
  next-onset clamp + 10 ms fade.
- Pinned data SHA-256 unchanged: `openepd.json`
  `0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c`.
- Built app: `<SYMROOT>/Debug/ReadAlong.app` with the 44-WAV bundle shipped
  inside `Contents/Resources/PhonicsAudio/` (verified byte-identical to the
  repo bundle).

### 验证 (Verification)

All commands from the repo root, 2026-12-22, exit code 0 unless noted. Full
forms in `test-candidate/README.md`.

| Check | Result |
| --- | --- |
| Playback smoke | 50/50 passed (adds `ː`-on-consonant/`aːː` fail-closed, bare `/e/` synthesis fail-closed, four composite-removal assertions, 44-count assertion) |
| Dictionary smoke | 19/19 passed (adds async `lookupBundled` sync-match, UK-nil-no-decode, concurrent word-keyed checks) |
| Coverage | 278,346 / 281,502 tokenized (98.88%) — unchanged |
| Reject classification | 3,156 unsupported = 1,523 `ɒ` + 1,003 UK `əʊ`/`eə` + 416 `ʔ` + 214 wikipron-only — unchanged; `wikitron` typo fixed in tool output |
| Dataset validator | `validate_openepd_candidate` 33/33 passed |
| Packaged-audio manifest | `OfflinePackagedAudioManifest` — repo bundle and `.app` bundle both ALL PASS (44 rows, canonical-key unique, bytes+SHA-256 match, no extra/missing files) |
| `ng.wav` re-trim | kept 0.060–0.374 s clamped before the second onset; burst scan reports exactly 1 burst (0.050–0.215 s); last-20 ms peak 0.0558 → 0.0018 (< 0.02 target) |
| Build | `xcodebuild -target ReadAlong -configuration Debug …` BUILD SUCCEEDED; 44 WAVs + manifest + provenance + `openepd.json` present in the `.app` |

### Act On findings → fixes → evidence

1. **Act On 1 (noted)** — manifest pre-parsed into `[String: String]`
   (`PhonicademyAudioCatalog.manifestIndex`) so UI-path lookups no longer re-split
   the full TSV per query; design.md now carries the composite-removal rationale
   (the round-1 "kept + documented" claim is corrected above).
2. **Act On 2 (doc)** — checklist B3/B4 replaced `better`/`city` (whose OpenEPD
   IPA already contains /ɾ/ and never exercises `/t̬/→ɾ`) with the override words
   `beautiful` `/ˈbjuːt̬əfəl/` and `uncomfortable` `/ʌnˈkʌmfɚt̬əbəl/`; D2 corrected
   to the four app-level overrides.
3. **Act On 3 (FAIL — blocker)** — `PhonicsAudioTrim.swift` clamps `keptEnd` into
   the silent gap before the next burst onset (20 ms guard) and applies a 10 ms
   linear fade; `ng.wav` regenerated and re-verified (above). The four
   unreachable composites (`nk/qu/u-e/x`) removed from the bundle per owner
   direction (raw MP3s preserved); `qu.wav`'s lost `/w/` is covered by the same
   removal. Bundle 48 → 44 WAVs; manifest + provenance regenerated;
   `OfflinePackagedAudioManifest` added to close the "only raw 49-MP3 candidate
   was validated" gap.
4. **Act On 4 (edge)** — j-merge bounds expression corrected to
   `index + 2 + $0.count` (was `index + 1`, masked by the outer check); mirrored
   in `OfflineIPARejectClassify.swift`; `ː` restricted to a single-symbol vowel,
   at most once (`pː`/`aːː` fail closed); bare `/e/` fails closed in synthesis
   (Samantha renders it byte-identically to `/ɝ/`, sha `28d1084e7e74`).
5. **Act On 5 (improvements)** — UK mode never touches the 28.97 MB decode
   (`.task(id:)` includes accent; `lookupBundled` returns nil before task
   access); async `lookupBundled` tests added (dictionary smoke 16 → 19).
6. **Act On 6** — no new findings this round; apostrophe normalization unchanged.

### Not executed / unverified

- Runtime playback + segment highlighting for `pin`/`read`/`listen` and the
  full A–D listening pass: not run; requires the built app and human ears.
  Checklist revised for round 2 (44 WAVs, B3/B4 override words, D2 four-word
  disclosure, `ng` clamp note).
- Human listening and owner sign-off: pending by design.

### 审查与审批 (Review and approvals)

- 人审① (business semantics/spec): 待审 (unchanged from round 1).
- 人审② (test freeze): 待审. Round-2 test revisions (composite-removal
  assertions, `ː`/`/e/` fail-closed, async dictionary checks, packaged-manifest
  validator) were made under the owner's fix authorization; no formal
  freeze/SHA record exists yet.
- 人审③ (final diff): 待审, stage not reached.
- Independent review: second agy round completed 2026-12-22 (recheck log) —
  Act On 1/2/4/5/6 PASS-with-findings, Act On 3 FAIL. All findings fixed above;
  the round-2 fixes themselves are 待复审 (pending re-review) and not considered
  cleared until the reviewer confirms.
- Git: no commit, no push, no PR, no sync/archive. Working tree intentionally
  left uncommitted per owner instruction.

---

## Round 3 — third agy review and its fixes

Review input: `/private/tmp/readalong-ipa-agy-round3-20261222.log`. Verdict:
**技术缺陷已基本清零** — Act On 1/2/4/5/6 technical fixes all PASS, Act On 3
technical fixes PASS — but **overall FAIL** because the human gates are open:
人工听审签收 (44 WAV + synthesis fallback) and App 运行态播放/高亮验收
(`pin`/`read`/`listen` etc.) have never been executed, and 人审①②③ are all
待审. Automated checks, waveform analysis, and PCM probes cannot substitute
for human sign-off; this record does not claim otherwise.

### 范围 (Scope)

- Same change and worktree; no commit. Round-3 edits:
  `ReadAlong/OfflineIPAPlayback.swift` (`aˈː` stress-skip flag, `/eː/`
  synthesis fail-closed, 79-word/83-occurrence comment fix),
  `test-candidate/OfflineIPAPlaybackSmoke.swift` (50 → 55 checks),
  `test-candidate/OfflinePronunciationDictionarySmoke.swift` (async UK proof
  restructured), `test-candidate/OfflineIPARejectClassify.swift` (stable
  sort), new `test-candidate/OfflineChipCoverage.swift`, refreshed
  `OfflineIPARejectClassify-results.txt`, and docs (`listening-checklist.md`
  B3/B4, `review.md` ng typo, `tasks.md` 48/48 → 44/44 + round-3 section,
  `test-candidate/README.md`).
- No audio asset changed in round 3 (the 44-WAV bundle was already verified
  100% byte-reproducible by the reviewer).

### 状态 (Status)

- Phase: round-3 technical items implemented; all programmatic checks green;
  clean macOS Debug build (with `ReadAlong/Models/` present in this coder
  tree) succeeded at the durable path below. Nothing committed.
- Overall verdict stays **FAIL until the human gates close** — that is a
  process state, not a code defect.
- Next: human runtime acceptance + listening sign-off → 人审①②③ → independent
  re-review of the round-3 fixes → owner final review.
- Blockers: human/process gates only (听审签收, 运行态验收, 人审①②③).

### 候选 (Candidate)

- No commit. HEAD = baseline `f3aeb33`; all work uncommitted.
- Audio bundle unchanged since round 2: 44 WAVs + manifest + provenance.
- Pinned data SHA-256 unchanged: `openepd.json`
  `0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c`.
- Durable build output (round-3 request): `/private/tmp/readalong-ipa-final-derived/`
  — `build.log` + `sym/Debug/ReadAlong.app` (validated: 44/44 manifest ALL
  PASS, bundle byte-identical to repo, `openepd.json` present).

### 验证 (Verification)

All commands from the repo root, 2026-12-22, exit code 0.

| Check | Result |
| --- | --- |
| Playback smoke | 55/55 passed (round 3 adds `aˈː` fail-closed, `aɪː` fail-closed, `ˈaː` attach control, `/eː/` synthesis fail-closed + tokenizable) |
| Dictionary smoke | 19/19 passed — UK check now runs **before** the first US query with the resource absent (stale copy deleted, 50 ms race window, dataset staged, US must decode): a mis-guarded UK call would cache a nil decode and fail the US check, so the pass genuinely proves UK never initializes `bundledTask` |
| Chip coverage (new `OfflineChipCoverage.swift`) | 281,502 total → 278,346 tokenizable → **278,267 chip-generatable (98.85%)**; blocked by bare `/e/`: **79 words**, by `/eː/`: 0, by other unmappable: 0; TTS-fallback occurrences `/ə/` 198,260, `/əɹ/` 17,449, `/ɾ/` 16,215, `/ʊɹ/` 1,203, `/a/` 301, `/ɜ/` 232, `/o/` 168 — matches the reviewer's independent measurement exactly |
| Coverage | 278,346 / 281,502 (98.88%) — unchanged |
| Reject classification | 3,156 unchanged; **now fully deterministic** (secondary reason-key sort; two consecutive runs byte-identical); results file refreshed |
| Dataset validator | `validate_openepd_candidate` 33/33 passed (raw 49 MP3s + pinned SHA untouched) |
| Packaged-audio manifest (repo bundle) | ALL PASS — 44 rows, 44 WAVs, canonical keys unique, bytes + SHA-256 match |
| Clean build + `.app` bundle validation | **BUILD SUCCEEDED** (exit 0, log `/private/tmp/readalong-ipa-final-derived/build.log`; this coder tree resolves `ReadAlong/Models/`); `.app` at `/private/tmp/readalong-ipa-final-derived/sym/Debug/ReadAlong.app` — 44 WAVs + manifest + provenance + `openepd.json` inside, `OfflinePackagedAudioManifest` ALL PASS at 44 rows, bundle byte-identical to repo, `ng.wav` clamped version confirmed (last-20 ms peak 0.0017) |

### Act On findings → fixes → evidence

1. **Act On 1 (doc)** — review.md round-2 line no longer lists `ng` among the
   removed composites (`nk/qu/u-e/x` only; `ng` was re-trimmed); tasks.md
   build item updated `48/48` → `44/44`.
2. **Act On 2 (checklist + edge)** — B3 `beautiful` Listen-for replaced with
   the measured route (b→b.wav, j→y.wav, uː→oo.wav, TTS ɾ/ə, f→f.wav, TTS ə,
   l→l.wav — the old text wrongly claimed ee/w recordings and TTS f/l);
   B4 seam described precisely (TTS ɚ→əɹ/ɾ/ə between f.wav and b.wav; TTS ə
   between b.wav and l.wav). Comment corrected: 79 wikipron words / 83
   occurrences (`sete` has two `/e/`). `/eː/` added to synthesis fail-closed
   (reviewer measured it renders byte-identically to `/ɝ/`, sha
   `28d1084e7e74`); `ː` occurs 0 times in preferred entries, so zero coverage
   impact. Actual playable chip coverage reported above (278,267 / 98.85%).
3. **Act On 3** — technical side already PASS per round-3 review (ng clamp,
   0 dead resources, 100% byte-reproducibility, raw MP3s intact). The FAIL is
   the human gate: listening sign-off + runtime acceptance — still open,
   cannot be closed by automation.
4. **Act On 4 (edge)** — `aˈː` now fail-closed: skipping a stress mark sets a
   flag that `ː` refuses to attach across (any token consumption resets it;
   the `jˈʊɹ` merge and leading-stress `ˈaː` are unaffected — smoke-proven).
   Reject classifier output made fully deterministic (count-then-reason sort).
5. **Act On 5 (test strength)** — the round-2 async trio ran US first, so the
   UK check could not prove "no task initialization". Restructured to
   missing-resource-first: delete stale staged copy → UK query (nil) → 50 ms
   window → stage dataset → US query must decode → cleanup. README `cp`
   instruction removed accordingly (the test self-manages the staged file).
6. **Act On 6** — no findings this round; apostrophe normalization unchanged.

### Not executed / unverified (human gates — explicitly NOT claimed)

- 人工听审签收 of the 44 WAVs (esp. `ng.wav` clamp and `n.wav` sustained
  nasal) and system-TTS fallback quality: NOT done.
- App runtime acceptance (`pin`/`read`/`listen`/`chair`/`beautiful`/
  `uncomfortable` playback + segment-highlight sync, About page, UK
  isolation): NOT done — requires the built app and a human at the keyboard.
- 人审①②③: all 待审. AI/agent review rounds are not human review and are
  recorded as such throughout.

### 审查与审批 (Review and approvals)

- 人审① (business semantics/spec): 待审.
- 人审② (test freeze): 待审 — round-3 test changes (55-check playback smoke,
  restructured async UK proof, chip-coverage tool, stable classifier sort)
  were made under the owner's fix authorization; no formal freeze/SHA record.
- 人审③ (final diff): 待审, stage not reached.
- Independent review: third agy round completed 2026-12-22 — technical fixes
  PASS, overall FAIL on human gates. The round-3 fixes themselves are 待复审.
- Git: no commit, no push, no PR, no sync/archive. Working tree intentionally
  left uncommitted per owner instruction.

---

## 2026-12-23 — Owner listening export recorded (browser pass; NOT a sign-off)

Review input: owner-provided export
`/Users/donhao/Downloads/listening-review-2026-12-23T15-30-56.json` (tool
`readalong-ipa-listening-webui`, exported 2026-12-23T15:30:56Z). Preserved
byte-identical as a review artifact:
`openspec/changes/offline-word-ipa/listening-review-2026-12-23T15-30-56.json`
— SHA-256
`248f53b5027606a03adb113a1cc011bb5d155bdb321a058c04d248c73a00916c`,
9,355 bytes, `cmp` against the source copy identical.

Source version: the export's `audioSource` is the packaged app bundle
`/private/tmp/readalong-ipa-final-derived/sym/Debug/ReadAlong.app/Contents/Resources/PhonicsAudio`
(round-3 clean build of baseline `f3aeb33` + the uncommitted work). Its
`phonicademy-manifest.tsv` / `phonicademy-trim-provenance.tsv` were re-checked
byte-identical to the repo bundle: SHA-256 `7fcac21b…404ccd1b` /
`dbe159d2…6ce0349e` (matches the round-4 log values).

### Independent validation of the export (2026-12-23, this session)

- All 44 export recording rows match `phonicademy-manifest.tsv` on
  file / grapheme / IPA / keyword; every `.app` WAV's bytes + SHA-256 were
  re-verified against the manifest — 0 mismatches, no missing or extra files.
- Recording statuses: **43 ok, 1 unsure, 0 issue**; the progress block is
  consistent with the rows. The single unsure is `r.wav` (/r/, "run") with an
  empty note — it remains **pending**, not closed.
- Words: **13/13 ok** — `pin`, `read`, `listen`, `chair`, `shop`, `church`,
  `she`, `beautiful`, `uncomfortable`, `stinky`, `dig`, `playground`,
  `traditionally`; progress block consistent.

### Scope limits — what this export does NOT cover

Per the export's own `browserPlaybackNote` (浏览器播放仅用于音频评审；最终验收
以应用内实测为准) and owner instruction:

- Browser playback only, for audio review; final acceptance is in-app.
- TTS synthesis steps (section-B seam judgments) were **skipped** — the export
  contains no TTS entries.
- Actual app runtime acceptance (section A playback/highlight sync, section D
  app-level checks) was **not executed and not signed off**.
- 人审①②③ remain 待审; no approval is invented or implied by this record.
- Git: no commit, no push, no PR; no code or audio changes in this session.
