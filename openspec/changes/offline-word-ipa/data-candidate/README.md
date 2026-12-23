# OpenEPD data candidate — `openepd.json`

Raw, byte-for-byte unmodified copy of the upstream OpenEPD artifact, fetched
for the `offline-word-ipa` change evaluation. Do not edit `openepd.json`;
re-fetch from upstream instead.

## Provenance

| Field | Value |
| --- | --- |
| Upstream repo | https://github.com/JackDanger/open-english-pronouncing-dictionary |
| Artifact path | `data/openepd.json` |
| Pinned commit | `f701f62f724dcc57155e67fe963adb119a9c2451` (default-branch HEAD at retrieval; commit dated 2026-05-14T17:53:26Z; repo status "v0.1 — first published release") |
| Retrieved | 2026-12-21, via `https://raw.githubusercontent.com/JackDanger/open-english-pronouncing-dictionary/f701f62f724dcc57155e67fe963adb119a9c2451/data/openepd.json` |
| Size | 28,972,934 bytes (~27.6 MiB) |
| SHA-256 | `0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c` |
| Schema doc | upstream `corpus/README.md#output-schema` |

## License

CC-BY-SA 4.0. Upstream `LICENSE` is "Creative Commons Attribution Share Alike
4.0 International"; upstream README: "OpenEPD is a synthesis of multiple open
phonetics corpi. You can use this freely under CC-BY-SA 4.0." Upstream also
notes WikiPron inherits Wiktionary's CC-BY-SA, which binds the merged corpus
to CC-BY-SA ("Why CC-BY-SA 4.0" in the README). Any redistribution or
derivative of this data carries that license's attribution and share-alike
requirements.

## Required upstream attributions (as stated by source)

Upstream README: "Upstream attributions for the merged data are listed in
`corpus/README.md` and preserved per-entry as the `ipa` source labels
(`misaki_gold`, `cmu`, `misaki_silver`, `wikipron`)."

Merged sources per upstream `corpus/README.md`:

| Source | Entries | License | Role |
| --- | --- | --- | --- |
| [Misaki `us_gold.json`](https://github.com/hexgrad/misaki/blob/main/misaki/data/us_gold.json) | 90,201 | Apache 2.0 | Vetted narrow IPA, highest-quality core (used by Kokoro TTS) |
| [CMUdict 0.7b](https://github.com/cmusphinx/cmudict) | 135,166 | BSD-style | Broad ARPABET, converted to IPA at build time |
| Misaki `us_silver.json` | 93,361 | Apache 2.0 | Less-vetted near-IPA, gap fill |
| [WikiPron `eng_latn_us_broad`](https://github.com/CUNY-CL/wikipron) | 101,371 | CC-BY-SA / Apache 2.0 | Wiktionary scrape, pronunciation variants |
| [`wordfreq`](https://pypi.org/project/wordfreq/) | n/a | MIT | Per-word rarity rank from Zipf frequency |