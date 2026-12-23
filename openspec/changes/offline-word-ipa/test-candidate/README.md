# test-candidate — OpenEPD offline-word-IPA validation harness

Tester prep for OpenSpec change `offline-word-ipa`. **Not app code** — these
are standalone Swift programs plus this README. They read the pinned OpenEPD
data candidate, the Phonicademy audio manifest, and the production tokenizer,
and assert the data facts the change plan depends on. They touch nothing and
change nothing; they only read and exit.

## Files

| File | Role |
| --- | --- |
| `validate_openepd_candidate.swift` | Data-integrity harness (Foundation + CryptoKit only, no package manifest): dataset pin/schema/records, preferred-source policy, raw 49-MP3 candidate manifest integrity, `/ə/` absence, `listen` playability conclusion. SHA-256 `0ac57f0bb85f11fd1b90e39f07445d3fc9cabc98a7df482c10121d244cbcf918`. |
| `OfflineIPAPlaybackSmoke.swift` | Production tokenizer / synthesis-mapping / recording-lookup smoke (55 checks; round 2 adds `ː`-placement fail-closed, bare `/e/` synthesis fail-closed, four composite-removal assertions, 44-row count; round 3 adds `aˈː`/`aɪː`/`ˈaː` length-mark and `/eː/` fail-closed). |
| `OfflinePronunciationDictionarySmoke.swift` | Dictionary source-priority / override / UK-isolation / apostrophe / async-`lookupBundled` smoke (19 checks; round 2 adds the async trio; round 3 reorders the UK check before the first US query with the resource absent so it actually proves no `bundledTask` initialization). |
| `OfflineIPADataCoverage.swift` | Strict-tokenizer coverage over the pinned dataset + listening-sample requirement. |
| `OfflineChipCoverage.swift` | Round 3: splits coverage into **tokenizable** vs **chip-generatable** entries (every token survives `normalizedToken`), reports the `/e/`-blocked word count and the TTS-fallback phone occurrences. Usage: `<openepd.json> <phonicademy-manifest.tsv>`. |
| `OfflineIPARejectClassify.swift` | Production-tokenizer reject classifier for the coverage breakdown. |
| `OfflinePackagedAudioManifest.swift` | Round 2: validates the **shipped** WAV bundle (repo `ReadAlong/PhonicsAudio/` or the `.app` copy) against its `phonicademy-manifest.tsv` — schema, canonical-key uniqueness, bytes + SHA-256, no extra/missing files. Closes the gap where only the raw 49-MP3 candidate was validated. |
| `AppleSpeechSynthProbe.swift` | AVSpeechSynthesizer PCM probe (CoreAudio process tap) for the Apple synthesis mapping. Results: `AppleSpeechSynthProbe-results.txt`. |
| `PhonicsAudioTrim.swift` | MP3→WAV single-burst trim tool (hand-rolled RIFF/WAVE writer) + `bursts`/`stats`/`manifest` subcommands. Round 2: next-onset clamp + 10 ms fade for trims whose release tail would reach the following burst (`ng.wav`); deterministic `excludedSources` skip list (k.mp3 dedupe + four unreachable composites). |
| `OfflineIPARejectClassify-results.txt` | Recorded classifier output (2026-12-22; round-2 re-run identical — 3,156 total). |
| `README.md` | This file. |

## IPA playback checks

These Swift checks exercise the production IPA tokenizer, the Apple synthesis
mapping, and exact recording lookup. They do not claim that an audio recording
is educationally accurate.

```sh
swiftc ReadAlong/OfflineIPAPlayback.swift \
  openspec/changes/offline-word-ipa/test-candidate/OfflineIPAPlaybackSmoke.swift \
  -o /private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/smoke-playback
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/smoke-playback
# Optional argument: manifest path. Default (repo root):
#   ReadAlong/PhonicsAudio/phonicademy-manifest.tsv

swiftc ReadAlong/OfflineIPAPlayback.swift \
  ReadAlong/OfflinePronunciationDictionary.swift \
  openspec/changes/offline-word-ipa/test-candidate/OfflinePronunciationDictionarySmoke.swift \
  -o /private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/smoke-dict
# No pre-copy step needed (round 3): the async checks self-manage
# openepd.json beside the binary — they delete any stale copy, run the
# UK-with-resource-absent proof first, stage the dataset for the US decode,
# and clean up afterwards. Just pass the dataset path as the argument:
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/smoke-dict \
  ReadAlong/openepd.json

swiftc ReadAlong/OfflineIPAPlayback.swift \
  openspec/changes/offline-word-ipa/test-candidate/OfflinePackagedAudioManifest.swift \
  -o /private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/packaged-audio
# Validate the repo bundle (expected row count 44):
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/packaged-audio \
  ReadAlong/PhonicsAudio 44
# And the copy inside a built .app:
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/packaged-audio \
  <SYMROOT>/Debug/ReadAlong.app/Contents/Resources/PhonicsAudio 44

swiftc ReadAlong/OfflineIPAPlayback.swift \
  openspec/changes/offline-word-ipa/test-candidate/OfflineIPADataCoverage.swift \
  -o /private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/coverage
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/coverage \
  ReadAlong/openepd.json

swiftc ReadAlong/OfflineIPAPlayback.swift \
  openspec/changes/offline-word-ipa/test-candidate/OfflineChipCoverage.swift \
  -o /private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/chip-coverage
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/chip-coverage \
  ReadAlong/openepd.json ReadAlong/PhonicsAudio/phonicademy-manifest.tsv

swiftc ReadAlong/OfflineIPAPlayback.swift \
  openspec/changes/offline-word-ipa/test-candidate/OfflineIPARejectClassify.swift \
  -o /private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/reject-classify
/private/var/folders/rx/8m126mm105v7bq5sf5fl8ms40000gn/T/opencode/phonics-audio/reject-classify \
  ReadAlong/openepd.json
```

The playback smoke covers: strict US tokenization (`pin`, `read`, `listen`,
affricates, diphthongs, length marks), fail-closed rejection (`ᵻ`, `ʔ`, UK
`əʊ`/`eə`, parentheses, unknown symbols), the single `jˈʊɹ` cross-stress
merge, no merge across other stress marks, round-2 `ː`-placement rules (single
vowel only, at most once; `pː`/`aːː` fail closed), Apple synthesis mapping
(`/ɚ/`→`əɹ`, `/t̬/`→`ɾ`, fail-closed `/ʔ/`/`ᵻ/` and bare `/e/` — Samantha
renders it byte-identically to `/ɝ/`), catalog equivalence
(`/ɡ/`→g, `/ɹ/`→r, `/ɛɹ/`→air, `/ɜɹ/`↔`/ɝ/`→ur, `/iː/`→ee distinct from
`/ɪ/`→i, no approximate `/ə/`), and round-2 removal of the four unreachable
composites (`nk`/`qu`/`u-e`/`x`) with the 44-row bundle count. The dictionary
smoke covers source priority,
the four audited override words, trimming/lowercasing, UK isolation,
curly-apostrophe normalization (`’`/`‘` → `'`), and round-2 async
`lookupBundled` (sync-match, UK nil without touching the decode task,
concurrent word-keyed results). The coverage check reports how
many pinned dictionary entries the current strict tokenizer can represent and
requires the three listening samples (`pin`, `read`, `listen`) to tokenize. The
reject classifier uses the production tokenizer to decide supported/unsupported
and attributes each rejected entry to its first unconsumed symbol, so the
coverage breakdown is reproducible rather than hand-counted.

The synthesis probe (`AppleSpeechSynthProbe.swift`) renders IPA-annotated
utterances through `AVSpeechSynthesizer` (en-US) and captures this process's
own output with a CoreAudio process tap, reporting speech-frame count, peak
amplitude, and SHA-256 per phoneme. It is the regression evidence for the
Apple synthesis mapping (`/ɚ/`→`əɹ`, `/t̬/`→`ɾ`, fail-closed `/ʔ/`/`ᵻ/`); see
`AppleSpeechSynthProbe-results.txt` and the design note on why content
equivalence (frames + peak) is reported instead of a byte-identical hash.
Round-2 note: the reviewer's deterministic `AVSpeechSynthesizer.write` probe
(byte-identical PCM hashes across runs) supersedes the process-tap probe's
non-reproducibility caveat — that caveat was method-specific, and the `.write`
route is bit-reproducible on this OS. It independently confirmed `/ə/`≡`/ɚ/`
(sha `28d1084e7e74` for bare `/e/` → `/ɝ/` mispronunciation, the basis of the
round-2 `/e/` fail-closed fix).

Recorded results (2026-12-22, repo root, strict tokenizer + equivalence table;
round-2/3 re-runs noted inline):

- Playback smoke: 40/40 passed (round 2: 50/50 after adding `pː`/`aːː`
  fail-closed, bare `/e/` synthesis fail-closed, four composite-removal
  assertions, and the 44-row bundle count; round 3: 55/55 after adding
  `aˈː`/`aɪː` fail-closed, `ˈaː` attach control, and `/eː/` fail-closed +
  tokenizable).
- Dictionary smoke: 16/16 passed (round 2: 19/19 after adding async
  `lookupBundled` sync-match, UK-nil-without-decode, and concurrent
  word-keyed checks; round 3: 19/19 with the UK check moved **before** the
  first US query and the resource absent — the test now genuinely proves the
  UK path never initializes `bundledTask`, since a mis-guarded UK call would
  cache a nil decode and fail the subsequent US check).
- Reject classification (round 3): output now fully deterministic — secondary
  reason-key sort eliminates the Dictionary-hash ordering of tied rows; two
  consecutive runs are byte-identical, counts unchanged.
- Packaged-audio manifest (round 2): repo bundle and `.app` bundle both ALL
  PASS — 44 rows, canonical keys unique, bytes + SHA-256 match, no
  extra/missing WAVs. Round 3 re-validated the durable `.app`
  (`/private/tmp/readalong-ipa-final-derived/sym/Debug/ReadAlong.app`):
  ALL PASS, bundle byte-identical to repo.
- Coverage: 278,346 / 281,502 entries tokenize (98.88%) — unchanged by round
  2. Round 3 (`OfflineChipCoverage.swift`): of the tokenizable entries,
  **278,267 (98.85% of all entries) are chip-generatable** — every token
  survives `normalizedToken`; exactly **79 words are blocked by bare `/e/`**
  (0 by `/eː/` — `ː` occurs 0 times in preferred entries), 0 by other
  unmappable symbols. TTS-fallback phone occurrences in chip-generatable
  entries: `/ə/` 198,260, `/əɹ/` 17,449, `/ɾ/` 16,215, `/ʊɹ/` 1,203, `/a/`
  301, `/ɜ/` 232, `/o/` 168. The 3,156 rejected
  entries break down as: 1,523 `ɒ` (UK/wikipron), 1,003 UK diphthongs
  `əʊ`/`eə`, 416 glottal stop `ʔ` (100% silent in AVSpeechSynthesizer), and
  214 wikipron-only symbols (`x`, `ɫ`, `ɐ`, `ɬ`, …). All rejections are
  intentional fail-closed behavior; the three listening samples tokenize.
  Reproduce with `OfflineIPARejectClassify.swift` (rows sum to 3,156;
  round-3 stable sort makes tied-row order deterministic across runs).
- Synthesis probe (macOS 27.2.1, en-US, process-tap capture): `/ə/` and `/ɚ/`
  render content-identically (≈17.3k speech frames, peak ≈0.544) and both
  differ from `/əɹ/` (≈13.3k frames, peak 0.629), confirming the `/ɚ/`→`əɹ`
  mapping produces an audible r-coloured vowel. `/ɾ/` is audible (peak 0.173)
  while `/t̬/` is near-silent (peak 0.035), confirming `/t̬/`→`ɾ`. `/ʔ/` and
  `/ᵻ/` are 100% silent (peak 0.000), confirming fail-closed rejection. The
  synthesizer is not bit-reproducible across runs on this OS, so equivalence is
  reported via alignment-invariant frames + peak rather than a raw PCM hash.

## Inputs (read-only)

| Input | Default (relative to the harness file) | Pinned SHA-256 |
| --- | --- | --- |
| OpenEPD dataset | `../data-candidate/openepd.json` | `0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c` (28,972,934 bytes, upstream commit `f701f62f724dcc57155e67fe963adb119a9c2451`) |
| Phonicademy manifest | `../../add-word-phonics/audio-candidate/phonicademy/manifest.tsv` | `a8868e8da6fd7c55dbcf2f6e4174b35d1d33c89fb4f4da0ec3dda5d3e459efbf` (49 rows) |

## Exact invocation

From a checkout root, primary invocation (interpreted, ~3 s on an M-series Mac):

```sh
cd openspec/changes/offline-word-ipa/test-candidate
swift validate_openepd_candidate.swift
```

Compile once and run the binary (same assertions, faster startup):

```sh
cd openspec/changes/offline-word-ipa/test-candidate
swiftc -O validate_openepd_candidate.swift -o validate_openepd_candidate
./validate_openepd_candidate
```

Override inputs explicitly (relative argument paths resolve against the
working directory):

```sh
swift validate_openepd_candidate.swift path/to/openepd.json \
  --manifest path/to/manifest.tsv
swift validate_openepd_candidate.swift --help
```

Default path resolution: the harness tries, in order, the harness file's own
directory (`#filePath`), the process working directory, and the executable's
directory; the first base where the default dataset path exists wins. If no
base resolves, it exits 2 and lists the candidates it tried. `#filePath` is
only as absolute as the path handed to the compiler, so compiling with an
absolute path (or running from the harness directory) is the most reliable
mode.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | All 33 assertions passed. |
| 1 | At least one assertion failed (each failure printed as `[FAIL nn]`). |
| 2 | Fatal: missing/unreadable input, unparsable JSON/TSV. Nothing was validated. |

## Assertions (33)

**1. Dataset pin & integrity**
1. Dataset byte size == 28,972,934.
2. Dataset SHA-256 (Apple CryptoKit) == pinned digest.

**2. Dataset schema & counts**
3. Top level is a JSON object.
4. Entry count == 281,502.
5. Every entry has exactly the keys `{rarity, ipa, alt_display}`.
6. Every `rarity` is an integral number.
7. Rarity values are a bijection onto 0…281,501 (sorted == full integer range, no gaps/duplicates).
8. Every `alt_display` is a non-empty string.
9. **No missing IPA records**: every entry has a non-empty `ipa` object.
10. No empty IPA value anywhere in the dataset.
11. Observed IPA source keys == pinned 9-key set (`misaki_gold`, `misaki_silver`, `cmu`, `cmu2`, `cmu3`, `cmu4`, `wikipron`, `wikipron2`, `wikipron3`).
12. Per-source counts match the pinned merged-artifact table (`cmu=126043 misaki_gold=89346 wikipron=77106 misaki_silver=77025 wikipron2=18037 cmu2=8444 wikipron3=3530 cmu3=513 cmu4=154`). Note: these are counts *in the merged artifact*; the upstream per-corpus counts in `data-candidate/README.md` (e.g. misaki_gold 90,201) differ because the merge dedupes/overwrites. The SHA-256 pin already guarantees byte-identity; this table is a readable regression guard.

**3. Exact sample records** (the three words used by the listening material)
13. `pin` == rarity 6404.0, ipa `{misaki_gold: pˈɪn, cmu: pˈɪn, wikipron: pɪn}`, alt_display `PIN`.
14. `read` == rarity 390.0, ipa `{misaki_gold: ɹˈid, cmu: ɹˈɛd, cmu2: ɹˈid, wikipron: ɹid, wikipron2: ɹɛd}`, alt_display `READ`.
15. `listen` == rarity 1421.0, ipa `{misaki_gold: lˈɪsən, cmu: lˈɪsən, wikipron: lɪsən}`, alt_display `LISTEN`.

**4. Preferred-source policy (misaki_gold first)**
Policy under test: first non-empty value along `misaki_gold → cmu → misaki_silver → wikipron`; numbered variants are a last-resort fallback.
16. The policy resolves a non-empty IPA for every entry (281,502/281,502).
17. `misaki_gold` is chosen for every entry that has it (present 89,346 == chosen 89,346; it never loses to a lower-priority source).
18. Policy picks `misaki_gold` `pˈɪn` for `pin`.
19. Policy picks `misaki_gold` `ɹˈid` for `read`.
20. Policy picks `misaki_gold` `lˈɪsən` for `listen`.
21. The fallback leg is exercised only by the two pinned cases with no primary source: `ea → wikipron2 "iə"`, `awre → wikipron2 "ɔɹ"`.

**5. Phonicademy manifest integrity & /ə/ absence**
22. Header is exactly `file grapheme ipa keyword source_page bytes sha256`.
23. Row count == 49.
24. Every row has 7 well-formed, non-empty required columns.
25. Every manifest-listed mp3 exists next to the manifest.
26. Every mp3 byte size matches the `bytes` column.
27. Every mp3 SHA-256 matches the `sha256` column.
28. **ASSERT: the manifest has NO /ə/ (U+0259) audio** — no `ipa` column contains schwa.
29. No row mentions "schwa" in file/grapheme/keyword/source_page.
30. mp3 files on disk exactly match the manifest file set (no unlisted audio).

**6. 'listen' playability conclusion**
31. The `listen` preferred IPA (`lˈɪsən`, source `misaki_gold`) contains schwa /ə/.
32. The manifest provides no /ə/ clip to cover that schwa (0 of 49 rows).
33. **ASSERT: `listen` CANNOT be declared fully playable with the Phonicademy candidate** — its preferred IPA needs /ə/, and the candidate manifest has no /ə/ audio. (Matches the standing note in `add-word-phonics/owner-review-materials.md`: the `listen` demo has no standalone schwa recording.)

## Recorded run (real output)

- Date: 2026-12-21. Environment: macOS 27.2.1 (26B131), arm64; Apple Swift 6.4.2 (swiftlang-6.4.2.1.9, clang-2100.4.1.1), target `arm64-apple-macosx27.2.0`.
- Repo: branch `feat/add-word-phonics-coder`, HEAD `f3aeb3383fdeefdfc82a9eae45d32727d458f9dc`; `openspec/changes/offline-word-ipa/` and `audio-candidate/` are untracked working files at run time.
- Command: `cd openspec/changes/offline-word-ipa/test-candidate && swift validate_openepd_candidate.swift`
- **Exit code: 0** (`33 passed, 0 failed`). Full output:

```text
OpenEPD offline-word-ipa candidate harness (tester prep; not app code)
script   : <repo>/openspec/changes/offline-word-ipa/test-candidate/validate_openepd_candidate.swift
dataset  : <repo>/openspec/changes/offline-word-ipa/test-candidate/../data-candidate/openepd.json
manifest : <repo>/openspec/changes/offline-word-ipa/test-candidate/../../add-word-phonics/audio-candidate/phonicademy/manifest.tsv
pinned upstream commit: f701f62f724dcc57155e67fe963adb119a9c2451

== 1. Dataset pin & integrity ==
[ok 01] dataset byte size matches pin — expected 28972934, actual 28972934
[ok 02] dataset SHA-256 matches pin (CryptoKit) — expected 0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c, actual 0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c

== 2. Dataset schema & counts ==
[ok 03] top level is a JSON object
[ok 04] entry count matches pin — expected 281502, actual 281502
[ok 05] every entry has exactly the keys {rarity, ipa, alt_display} — checked 281502 entries
[ok 06] every rarity is an integral number — checked 281502 entries
[ok 07] rarity values are a bijection onto 0...281501 — count 281502, min 0.0, max 281501.0
[ok 08] every alt_display is a non-empty string — checked 281502 entries
[ok 09] no missing IPA records (every entry has a non-empty ipa object) — checked 281502 entries
[ok 10] no empty IPA values anywhere in the dataset — checked 281502 entries
[ok 11] observed IPA source keys equal the pinned key set — observed ["cmu", "cmu2", "cmu3", "cmu4", "misaki_gold", "misaki_silver", "wikipron", "wikipron2", "wikipron3"]
[ok 12] per-source IPA counts match the pinned table — cmu=126043 cmu2=8444 cmu3=513 cmu4=154 misaki_gold=89346 misaki_silver=77025 wikipron=77106 wikipron2=18037 wikipron3=3530

== 3. Exact sample records ==
[ok 13] exact record 'pin' — rarity=6404.0, alt_display=PIN, ipa=3 sources
[ok 14] exact record 'read' — rarity=390.0, alt_display=READ, ipa=5 sources
[ok 15] exact record 'listen' — rarity=1421.0, alt_display=LISTEN, ipa=3 sources

== 4. Preferred-source policy (misaki_gold first) ==
[ok 16] policy resolves a non-empty IPA for every entry — 281502/281502 entries resolve
[ok 17] misaki_gold is chosen for every entry that has it — present 89346, chosen 89346
[ok 18] policy picks misaki_gold for 'pin' — source=misaki_gold, value=pˈɪn
[ok 19] policy picks misaki_gold for 'read' — source=misaki_gold, value=ɹˈid
[ok 20] policy picks misaki_gold for 'listen' — source=misaki_gold, value=lˈɪsən
[ok 21] fallback leg is exercised only by the pinned 'ea' and 'awre' cases — actual ["awre->wikipron2:\"ɔɹ\"", "ea->wikipron2:\"iə\""]

== 5. Phonicademy manifest integrity & /ə/ absence ==
[ok 22] manifest header is exactly file/grapheme/ipa/keyword/source_page/bytes/sha256 — actual file	grapheme	ipa	keyword	source_page	bytes	sha256
[ok 23] manifest row count matches pin — expected 49, actual 49
[ok 24] every manifest row has 7 well-formed columns — checked 49 rows
[ok 25] every manifest-listed mp3 exists next to the manifest — checked 49 files
[ok 26] every mp3 byte size matches the manifest bytes column — checked 49 files
[ok 27] every mp3 SHA-256 matches the manifest sha256 column — checked 49 files
[ok 28] ASSERT: manifest has NO /ə/ (U+0259) audio — no ipa column contains schwa — checked 49 ipa labels
[ok 29] no manifest row mentions schwa in file/grapheme/keyword/source_page — checked 49 rows
[ok 30] mp3 files on disk exactly match the manifest file set (no unlisted audio) — disk 49, manifest 49

== 6. 'listen' playability conclusion ==
[ok 31] 'listen' preferred IPA contains schwa /ə/ — preferred IPA "lˈɪsən" (source misaki_gold)
[ok 32] manifest provides no /ə/ clip to cover that schwa — 0 of 49 manifest rows carry schwa
[ok 33] ASSERT: 'listen' CANNOT be declared fully playable with the Phonicademy candidate — preferred IPA "lˈɪsən" needs /ə/, but the candidate manifest has no /ə/ audio

33 passed, 0 failed
exit code: 0
```

(`<repo>` is the checkout root; the real run printed absolute paths.)

### Invocation matrix actually exercised (all on 2026-12-21)

| Invocation | Result |
| --- | --- |
| `swift validate_openepd_candidate.swift` from `test-candidate/` | exit 0, 33/33 (recorded above, ~3 s) |
| `swiftc -O … && ./validate_openepd_candidate` from `test-candidate/` | exit 0, 33/33 |
| `swift openspec/changes/offline-word-ipa/test-candidate/validate_openepd_candidate.swift` from repo root | exit 0, 33/33 |
| Explicit dataset path + `--manifest` from repo root | exit 0, 33/33 |
| `--help` | exit 0 |

### Negative controls (prove the harness can fail)

| Scenario | Result |
| --- | --- |
| Dataset copy mutated to same size (`"THE"`→`"TH3"` in the first entry's `alt_display`, JSON still valid) | exit 1, `32 passed, 1 failed`; only `[FAIL 02] dataset SHA-256 matches pin` fires — pin check has teeth |
| Dataset truncated to first 1 MB | exit 2, FATAL after `[FAIL 01]` size + `[FAIL 02]` SHA-256 (`dataset is not valid JSON`) |
| Nonexistent dataset path argument | exit 2, FATAL `cannot read dataset at …` |
| Harness binary compiled with a relative path, run from a working directory where no default base resolves | exit 2, FATAL listing the manifest candidates tried, asks for an explicit path |

## Limits (what this harness does NOT prove)

- It validates data integrity, schema, counts, exact records, and policy
  feasibility. It does **not** assess pronunciation quality, accent
  suitability, or teaching quality — those remain human listening review.
- Manifest SHA-256 checks prove the candidate mp3s are self-consistent with
  their manifest, not that the candidate is approved for shipping.
- The `listen` conclusion is about coverage of the Phonicademy candidate
  manifest as it stands on 2026-12-21; a future candidate with an /ə/ clip
  would need a deliberate re-run and re-pin.
- Pinned counts/records must only change together with a deliberate re-pin of
  the dataset (new upstream commit + SHA-256 recorded in
  `data-candidate/README.md`); the harness fails loudly otherwise.
