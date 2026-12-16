# KDocAI 1.0.0 reference

Author Divyanshu Sinha - MIT - KingCobra 2.10.2 - KGPU 2.2.0

## 1. Command line

`kdai [command] [options] [files]`. A bare file name means `summarize`. Exit codes: 0 ok, 1 runtime error, 2 usage error.

| option | meaning |
|---|---|
| `-r, --ratio R` | fraction of usable sentences to keep (default 0.2, bounded by 1..12 sentences) |
| `-n, --sentences N` | exactly N sentences |
| `-w, --words N` | stop at about N words |
| `--style S` | `paragraph` `bullets` `numbered` `tldr` |
| `-f, --format F` | `text` `md` `json` |
| `-q, --query TEXT` | focus on a question or topic (`--weight`-independent; blend 0.6) |
| `-s, --by-section` | spread the budget over headings; sections with nothing relevant are skipped |
| `-c, --compress` | drop leading connectives, parentheticals, intensifiers |
| `-k, --keywords N` | N key terms (unigrams and two-word phrases) |
| `--lambda L` | MMR relevance/redundancy trade-off, 0..1 (default 0.72) |
| `--weight W` | blend of the neural score with the heuristic when a trained model is loaded (default 0.65) |
| `--chunk N` | sentences scored per pass before map-reduce (default 700) |
| `-m, --model FILE` / `$KDAI_MODEL` | trained model |
| `-d, --device D` | `auto` (KGPU on a real GPU, host loops otherwise), `gpu` (always KGPU), `cpu` |
| `-S, --session NAME` | record in a session |
| `-o, --out FILE`, `--stats`, `--no-title`, `--no-color` | output controls |

Other commands: `keywords`, `train`, `eval`, `repl`, `session list|show|delete|export`, `model info FILE`, `info`, `bench [--sents N]`, `version`, `help`.
Training options: `--epochs --batch --lr --dim --hidden --buckets --seed --pseudo --fresh`.

Interactive mode commands (leading `:` or `/` optional): `load paste docs use sum more shorter ask focus unfocus style format set keywords like dislike learn model savemodel history show save export help quit`. Free text is treated as a question about the current document.

## 2. Library API (all names start with `kd_`)

Summarizer: `kd_new(device, model_path|null) -> *KdSummarizer`, `kd_free`, `kd_set_model`, `kd_is_trained`.
Summaries: `kd_summarize(s, doc, &cfg)`, `kd_summarize_text(s, name, text, fmt, &cfg)`, `kd_summarize_file(s, path, &cfg)` -> `*KdSummary`
(`text`, `ids`, `rel`, `texts`, `keywords`, `n_usable`, `words_in`, `words_out`, `chunks`, `secs`), `kd_summary_stats`, `kd_summary_free`, `kd_render` (re-render with another style).
Config: `kd_cfg_default()` -> `KdCfg` (fields: ratio nsent nwords min_sent max_sent model_weight mmr_lambda embed_weight tau damping iters min_rel min_words max_words chunk by_section query query_weight compress style format keywords show_title device).
Documents: `kd_doc_load`, `kd_doc_from_text`, `kd_doc_free`; `KdDoc` has `title`, `sents` (text, nwords, section, block, kind, emph), `sections`.
Other: `kd_keywords(doc, n, &out)`, `kd_rouge(candidate, reference)` -> `KdRouge{r1,r2,rl}`.
Training: `kd_collect_pairs`, `kd_train(s, &pairs, &KdTrainCfg, &KdTrainResult)`, `kd_eval`, `kd_learn_feedback`, `kd_model_save/load/describe`.
Sessions: `kd_sess_new/load/save/delete/list/export`, `kd_sess_add_file/add_text`, `kd_sess_summarize`, `kd_sess_feedback`, `kd_sess_learn`.
Errors never abort: functions return `null` / `false` / negative and `kd_error()` holds the message.
Compute layer: `KdDev`, `KdMat`, `kd_gemm`, `kd_unary`, `kd_binary`, ... run on KGPU or host loops with the same results.

## 3. KDAI-Net

For sentence i: `x_i` = L2-normalised hashed TF-IDF (V buckets, unigrams weight 1, bigrams 0.5, sublinear tf, idf over the document's sentences);
`z_i = x_i E`; `h_i = relu(z_i W1 + f_i U1 + b1)`; `p_i = sigmoid(h_i w2 + b2)`. `f_i` is the 14-value feature row: relative position, is-first, first
in section, first in paragraph, length, length-in-range, centroid cosine, title/heading cosine, digit ratio, cue phrase, emphasis, TextRank, list item, quote.
Defaults V=2048, D=48, H=64 (about 130k parameters at those sizes; the sample models use smaller ones).
Training minimises weighted binary cross-entropy with Adam (beta 0.9/0.999), L2 on weights, gradients derived by hand and computed with `gemm`, element-wise maps and column sums on the device.
When a trained model is loaded the learned embedding also contributes `embed_weight` of the sentence similarity used for MMR.

## 4. File formats

`.kdm` (little-endian): 16 x int64 header (magic `0x314D444B`, format 1, V, D, H, K=14, trained, epochs, docs, sents, seed, created, val_rouge1 x 1e6, 3 reserved),
64-byte name, float32 parameters in the order E[VxD], W1[DxH], U1[KxH], b1[H], w2[H], b2[1], then an int64 checksum. Loading verifies size, dimensions and checksum.

`.kds` session: tab-separated lines (`KDAI-SESSION 1`, `name`, `created`, `updated`, `model`, `cfg k=v ...`, `cur`, `doc fmt name path text`, `turn doc stamp cmd output`,
`fb doc sentence label text`, `last doc ids...`); text fields escape `\n \r \t \\`. Session names allow letters, digits, `- _ .` only.

## 5. Notes

- Memory: one analysis holds an S x S similarity matrix and an S x V dense block on the device; `--chunk` bounds S.
- Sentences with fewer than 4 or more than 90 words are never selected (`min_words`, `max_words`).
- Near duplicates (similarity above 0.82 to a chosen sentence) are skipped, so a request for N sentences can return fewer on repetitive text.
- Run with `KCS_FLAGS=--check tests/run_all.sh` for host-only runtime checks; KGPU wraps integers on purpose inside its kernel cache, so `--check` stops there.
