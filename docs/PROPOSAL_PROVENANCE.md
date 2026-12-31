# Proposal PDF provenance

The proposal source is [PROPOSAL.md](PROPOSAL.md). Regenerate locally using
`python scripts/proposal_pdf.py` (Python + PyMuPDF 1.26.6 + fonttools).
The generator uses already-installed Noto Sans CJK SC Regular and Bold, does
not download fonts, checks both TTC SHA-256 digests before embedding and checks
font metadata for SIL OFL. Both faces identify version 2.004 and copyright
© 2014-2021 Adobe; the original system package attribution identifies Google.
The accompanying [OFL text](../licenses/noto-cjk/OFL.txt) reproduces that license.
Only subsets are embedded in a document, no standalone font files are distributed.
This is not a linked runtime dependency. Previous PDF font provenance is not
assumed to be covered by the project Apache license. Source and PDF have the same
proposal content; the PDF includes a font credit.

Reviewed generated PDF SHA-256: `b9a538ef683c2b755712e405edc776c13d8db380ef68ae02fc3753a4e985f073`.

When updating the proposal, regenerate and inspect the one-page rendered result,
review the emitted font metadata, and update this digest.
