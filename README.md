# KDocAI (KDAI) 1.0.0

A trainable document summarizer for **TXT** and **Markdown**, written in **KingCobra 2.10.2** and accelerated with **KGPU 2.2.0**.

- Author: Divyanshu Sinha ([github.com/DivyanshuSinha136](https://github.com/DivyanshuSinha136))
- License: MIT

## What it is, and what it is not

KDocAI is a compact **extractive** summarizer driven by a small neural scorer. It picks the sentences that best represent a
document; it does not write new sentences. The scorer (KDAI-Net, about 35k parameters by default) is trainable on your own
(document, reference summary) pairs, and every heavy step (similarity matrices, TextRank, the network's forward and backward
passes, Adam) is expressed as KGPU matrix operations. It is a library for fast, predictable, offline summaries, not a
billion-parameter generative language model.

## Quick start

```sh
./build.sh                                   # builds ./kdai  (needs kcs 2.10.2; KGPU is vendored in deps/kgpu)

./kdai corpus/solar.md                       # a 20% summary
./kdai notes.txt -n 3 --style bullets -k 6   # 3 sentences, bullets, 6 keywords
./kdai report.md -q "budget risks" --stats   # focus on a question
./kdai report.md -s -f md -o summary.md      # one slice per heading, Markdown out
cat article.txt | ./kdai - -w 80             # stdin, about 80 words

./kdai train corpus -o my.kdm                # train on name.md + name.summary.txt pairs
./kdai eval  corpus -m my.kdm                # ROUGE-1/2/L: heuristics vs lead vs model
./kdai repl --session thesis                 # interactive, persistent session
```

Without `kcs build`, run directly: `kcs run -I deps/kgpu cli/kdai.kc -- corpus/solar.md -n 3`.

## How it works

1. **Load**: `.txt` / `.md` become sentences with structure (sections, paragraphs, lists, quotes, emphasis).
2. **Analyse on the device**: hashed unigram+bigram TF-IDF vectors; similarity `X·Xᵀ`; TextRank by power iteration on a
   softmax-normalised similarity graph; relevance to the document centroid, its headings and your query.
3. **Score**: 14 hand-made features and the sentence embedding feed KDAI-Net (`embedding → ReLU hidden → sigmoid`), blended with
   a heuristic salience score. Without a trained model the heuristic alone is used.
4. **Select**: MMR (relevance minus redundancy) under a sentence, ratio or word budget; per-section budgets optional.
5. **Long documents**: scored in chunks (`--chunk`), best candidates re-analysed together (map-reduce), so memory stays bounded.
6. **Render**: text / Markdown / JSON, paragraph / bullets / numbered / tldr, optional light compression and keywords.

## Training

```sh
kdai train DIR -o model.kdm [--epochs 60] [--dim 48] [--hidden 64] [--buckets 2048] [--lr 0.01] [--batch 64]
kdai train DIR --pseudo ...                 # no references: distil the heuristic salience
kdai train DIR -m model.kdm ...             # continue training an existing model (--fresh to restart)
```

`DIR` holds `name.md|name.txt` with `name.summary.txt` (or `.summary.md`, `.ref.txt`), or give a tab/comma separated manifest.
Sentence targets are the share of each sentence covered by the reference (unigram + bigram), mixed with its rank in the document.
With 12 or more documents 20% are held out for validation and the best epoch is kept; with fewer, the report says it measures fit,
not generalisation.

In an interactive session you can also teach the model by hand: `like 2`, `dislike 4`, then `learn`.

## Sessions

`kdai repl --session NAME` (or `--session NAME` on `summarize`) stores documents, settings, every summary and your feedback in
`~/.kdocai/sessions/NAME.kds` (override the location with `KDAI_HOME`). Follow-ups build on the current document:
`more`, `shorter`, `ask QUESTION` (or just type the question), `focus TEXT`, `style bullets`, `set ratio 0.3`, `keywords`,
`history`, `export FILE` (Markdown transcript). `kdai session list|show|delete|export` manages them.

## Library use

```kingcobra
import "kdocai.kc";

let s = kd_new(KD_DEV_AUTO, null);                 // KGPU if a GPU exists; host loops otherwise; or a .kdm path
var cfg = kd_cfg_default();
cfg.nsent = 3; cfg.style = KD_STYLE_BULLETS; cfg.keywords = 5;
let r = kd_summarize_file(s, "report.md", &cfg);   // null + kd_error() on failure
println(r->text);
kd_summary_free(r); kd_free(s);
```

See `examples/` (summarize, train, session) and `docs/KDocAI.md` for the full API, file formats and options.

## Layout

```
kdocai.kc            umbrella import
cli/kdai.kc          command-line entry point
src/kdai_util.kc     vectors, strings, map, files, RNG        src/kdai_text.kc     tokenizer, stemmer, sentence splitter
src/kdai_doc.kc      TXT / Markdown parsing                    src/kdai_compute.kc  KGPU + host matrix backend
src/kdai_features.kc analysis, TextRank, features              src/kdai_model.kc    KDAI-Net, .kdm files
src/kdai_rank.kc     relevance, MMR                            src/kdai_rouge.kc    ROUGE-1/2/L
src/kdai_summ.kc     summarizer, map-reduce, rendering         src/kdai_train.kc    GPU training, feedback learning
src/kdai_session.kc  sessions                                  src/kdai_cli.kc      commands, interactive mode
corpus/ models/ examples/ tests/ docs/ deps/kgpu (vendored KGPU 2.2.0)
```

## Verification and honest limits

- `tests/run_all.sh`: 58 checks plus parity tests, all passing here. The KGPU path (forward pass, similarity, TextRank, and a full
  training run) gives the same numbers as the host-loop path (training loss identical to 5 digits).
- **No physical GPU was available where this was built.** The KGPU kernels were verified on KGPU's CPU interpreter, which is a
  reference validator and slow; on a real device, `kdai bench` reports the speed-up. Real-GPU runs are untested by the author of this build.
- Tested on Linux x86-64. The macOS and Windows file/terminal code paths are written but untested.
- **Model quality:** the demo model is trained on 10 tiny documents. Leave-two-out cross-validation over them gave mean ROUGE-1
  0.406 (model) vs 0.413 (heuristics) vs 0.389 (lead): no gain from so little data. The heuristics-only default is the sensible
  choice until you train on a real corpus; ten documents prove the training loop works, not that the model generalises.
- English-oriented (stop words, stemmer, cue phrases); other languages work only through the language-neutral parts.
- Extractive: output sentences are the document's own; `--compress` only trims filler.
