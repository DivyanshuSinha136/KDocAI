# Changelog

## 1.0.0
First release.
- TXT and Markdown loading (front matter, headings, lists, quotes, code/tables skipped, setext and plain-text headings)
- Sentence splitter with abbreviation, initial, decimal and quote handling
- GPU analysis with KGPU 2.2.0: hashed TF-IDF vectors, similarity, TextRank, centroid / title / query relevance
- KDAI-Net, a trainable neural salience model (hashed embedding + hidden layer + hand-made features); `.kdm` model files with checksum
- Training on the GPU (forward, backward and Adam as KGPU ops): supervised, pseudo-label and feedback modes
- MMR selection, query-focused summaries, per-section budgets, word budgets, compression, keywords, map-reduce for long documents
- Output as text, Markdown or JSON; paragraph, bullets, numbered and TL;DR styles
- Persistent sessions with follow-ups (more, shorter, ask, focus), like / dislike feedback and `learn`
- `kdai` command line with an interactive mode
- Host fallback for every GPU operation, verified identical to the KGPU path
