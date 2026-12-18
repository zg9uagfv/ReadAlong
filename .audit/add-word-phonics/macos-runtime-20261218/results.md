# macOS runtime check — 2026-12-18

Candidate: `feat/add-word-phonics-coder`; the seven source/configuration SHA-256 values in `owner-review-materials.md` match the agy round-6 PASS candidate. App: `/tmp/readalong-round6-macos-isolated-dd/Build/Products/Debug/ReadAlong.app`, bundle `com.example.ReadAlong.Round6Review`. This isolated bundle was used for UI checks.

## Observed

- Opened the existing `I see a pin.` sample and the `pin` word card. The card showed `/pɪn/`, Speak, Phonics and View rules. Initially the phonics row was collapsed.
- Expanded Phonics. Accessibility state showed `Playing` with `/p/` selected; tapping the `/ɪ/` button changed the selected segment to `/ɪ/`. A later fresh state query showed no selected phoneme and the Phonics control at its idle icon. Because the playback/action timing did not isolate the stop transition, this run does **not** count as a verified stop test. Screenshots: `pin-phonics-start.png`, `pin-phoneme-i-selected.png`, `pin-phonics-stopped.png`.
- Opened View rules. The word-specific card showed the short-i rule and `sit`/`pin` examples. All Rules showed `sh /ʃ/`, `ch /tʃ/` with the `school` `/k/` exception, and short `i /ɪ/`. Back returned to the `pin` word card. Screenshots: `pin-rules.png`, `all-rules.png`, `rule-return-to-card.png`.
- Entered `I read a book.` in this isolated app and opened `read`. The word card showed `/riːd/` and Speak, with no Phonics entry. Screenshot: `p08-read-card.png`.

## Owner listening confirmation

At 2026-12-18 15:36 +07:00 the owner stated in chat, immediately after listening to the current macOS candidate, “审核了，没问题”. Record this as the owner's positive listening feedback for the current candidate's pronunciation. The owner did not enumerate words, IPA segments, or accents in that message, so it does not establish per-phoneme coverage. This does not sign off the full human review gate ③.

## Limits

- UI state and screenshots do not prove acoustic output. The owner supplied the listening verdict above; no system-audio recording was captured in this run.
- P05 stop/cancel is still unverified in this run; the idle screenshot alone does not establish which action ended playback.
- Full accent comparison, every phoneme, example-word audio, narrow-window layout, and VoiceOver were not checked here.
- P02 offline dictionary behavior and P06 failure handling were not run. P06 still needs Tester/owner disposition because the frozen scenario refers to deleted WAVs.
- The `read` double-click opened a word card with no Phonics button. `school` exception content was confirmed in the rule table; a separate `school` card was not opened in this run.
- iPad checks are intentionally omitted at the owner's request.

No application source was changed in this run. The article text was entered only in the isolated QA app.
