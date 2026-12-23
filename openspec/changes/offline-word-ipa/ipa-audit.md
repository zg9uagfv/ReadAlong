# IPA validation audit

Checked on 2026-12-21 against Cambridge US pronunciation entries. The selected IPA for the visible word and the phoneme chips must come from the same source; the UI now prefers the offline IPA used to build the chips instead of showing an unrelated online variant above them.

| Word | OpenEPD preferred value before audit | Cambridge US reference | Disposition |
| --- | --- | --- | --- |
| `pin` | `pˈɪn` | `/pɪn/` | Matches; the curated entry already displays `/pɪn/`. |
| `read` | `ɹˈid` (plus `ɹˈɛd` in another source) | Present `/riːd/`; past `/red/` | Added the missing length mark for the present-tense default. The click-word UI has no sentence-level tense disambiguation, so past-tense `read` remains a known ambiguity. |
| `listen` | `lˈɪsən` | `/ˈlɪs.ən/` | Same segment sequence and schwa; stress notation differs. |
| `playground` | `plˈeɪɡɹˌaʊnd` | `/ˈpleɪ.ɡraʊnd/` | Removed the unsupported secondary-stress mark and kept the US rhotic segment. |
| `beautiful` | `bjˈuɾəfəl` | `/ˈbjuːt̬əfəl/` | Added vowel length and used Cambridge's US flap notation. |
| `uncomfortable` | `ˌʌnkˈʌmfəɹɾəbəl` | `/ʌnˈkʌmfɚt̬əbəl/` (Cambridge also lists a reduced variant) | Replaced the source-preferred sequence that inserted adjacent `/ɹɾ/` with the complete Cambridge US variant. This also resolves the prior header/chip mismatch, where online IPA omitted phones that the OpenEPD chip row contained. |
| `traditionally` | `tɹədˈɪʃənəli` | `/trəˈdɪʃənəli/` | Same segment sequence; IPA uses `ɹ` for the English r sound. |

Sources: [Cambridge US pronunciation for pin](https://dictionary.cambridge.org/pronunciation/english/pin), [read](https://dictionary.cambridge.org/pronunciation/english/read), [listen](https://dictionary.cambridge.org/pronunciation/english/listen), [playground](https://dictionary.cambridge.org/us/dictionary/english/playground), [beautiful](https://dictionary.cambridge.org/us/pronunciation/english/beautiful), [uncomfortable](https://dictionary.cambridge.org/us/dictionary/english/uncomfortable), and [traditionally](https://dictionary.cambridge.org/us/dictionary/english/traditional).

This is a focused audit of the seven tested words, not a manual validation of all 281,502 OpenEPD entries. Automated token coverage only confirms that the current tokenizer can represent the characters; it does not prove pronunciation correctness. The present-tense `read` default remains context-sensitive, and the audio still needs human listening review.
