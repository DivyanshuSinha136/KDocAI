<div align="center">

<img src="assets/banner.svg" alt="KDocAI API reference" width="100%">

# KDocAI API Reference

**Library API for KDocAI 1.0.0 · KingCobra 2.10.2 · KGPU 2.3.0**

[Conventions](#conventions) ·
[Quick tour](#quick-tour) ·
[Configuration](#configuration) ·
[Summarizing](#summarizing) ·
[Documents](#documents) ·
[Models](#models) ·
[Training](#training) ·
[Sessions](#sessions) ·
[Compute](#compute) ·
[Text utilities](#text-utilities) ·
[Output formats](#output-formats)

</div>

<img src="assets/divider.svg" alt="" width="100%">

Everything public starts with `kd_` (functions), `Kd` (types) or `KD_` (constants). Import the whole library with one line:

```kingcobra
import "kdocai.kc";
```

How to get it: see [Install](README.md#library) in the README. This document lists what each function takes and returns, who owns
each result, and how errors are reported.

<a id="conventions"></a>
<h2><img src="assets/icons/gear.svg" width="32" height="32" align="absmiddle" alt=""> Conventions</h2>

### Errors

Library functions **never abort**. On failure they return `null`, `false` or a negative number, and put a message in
`kd_error()`:

```kingcobra
let r = kd_summarize_file(s, "missing.md", &cfg);
if r == null { println("error:", kd_error()); }     // e.g. "cannot read missing.md"
```

`kd_error()` holds the *last* error and is never cleared by a success, so read it only after a call that failed.
`kd_set_error(msg)` sets it (useful in code that wraps the API).

### Ownership

| You get | Release it with |
|---|---|
| `*KdSummarizer` from `kd_new` | `kd_free` |
| `*KdSummary` from any `kd_summarize*` or `kd_sess_summarize` | `kd_summary_free` (also frees a document the call loaded itself) |
| `*KdDoc` from `kd_doc_load`, `kd_doc_from_text` | `kd_doc_free` |
| `*KdModel` from `kd_model_new`, `kd_model_load` | `kd_model_free`, or hand it to `kd_set_model`, which takes ownership |
| `*KdSession` from `kd_sess_new`, `kd_sess_load` | `kd_sess_free` |
| `*KdDev`, `*KdMat`, `*KdNet` | `kd_dev_close`, `kd_mat_free`, `kd_net_free` |
| `*KdAn` from `kd_analyze*`, `kd_score_ids*` | `kd_an_free` |
| a `*u8` described as "new string" (for example `kd_summary_stats`, `kd_model_describe`, `kd_sess_export`, `kd_compress`) | `free(p)` |
| strings pushed into a `Vec<*u8>` by `kd_keywords`, `kd_tokenize`, `kd_split_sentences`, `kd_sess_list` | `kd_free_strings(&v)` |

`kd_summarize(s, doc, cfg)` does **not** take the document: you still free `doc`. A summary from `kd_summarize_file` or
`kd_summarize_text` owns its document, and `kd_summary_free` releases it.

### Constants

| Group | Values |
|---|---|
| Device | `KD_DEV_AUTO` (0: KGPU on a real GPU, host loops otherwise) · `KD_DEV_GPU` (1: always KGPU, a KGPU CPU interpreter counts) · `KD_DEV_HOST` (2: never KGPU) |
| Style | `KD_STYLE_PARAGRAPH` (0) · `KD_STYLE_BULLETS` (1) · `KD_STYLE_NUMBERED` (2) · `KD_STYLE_TLDR` (3) |
| Output | `KD_OUT_TEXT` (0) · `KD_OUT_MD` (1) · `KD_OUT_JSON` (2) |
| Input format | `KD_FMT_TXT` (0) · `KD_FMT_MD` (1) |
| Sentence kind | `KD_K_PARA` (0, prose) · `KD_K_LIST` (1, list item) · `KD_K_QUOTE` (2, block quote) |
| Model defaults | `KD_DEFAULT_V` = 2048 · `KD_DEFAULT_D` = 48 · `KD_DEFAULT_H` = 64 · `KD_K` = 14 (features per sentence) |

`KDAI_VERSION` is the library version string (`"1.0.0"`).

<img src="assets/divider.svg" alt="" width="100%">

<a id="quick-tour"></a>
<h2><img src="assets/icons/rocket.svg" width="32" height="32" align="absmiddle" alt=""> Quick tour</h2>

```kingcobra
import "kdocai.kc";

fn main() -> int {
    let s = kd_new(KD_DEV_AUTO, null);                       // null model = heuristics only
    if s == null { println("error:", kd_error()); return 1; }

    var cfg = kd_cfg_default();
    cfg.nsent = 3; cfg.style = KD_STYLE_BULLETS; cfg.keywords = 5;

    let r = kd_summarize_file(s, "report.md", &cfg);
    if r == null { println("error:", kd_error()); return 1; }
    println(r->text);                                        // the rendered summary
    println(kd_summary_stats(r));                            // "3 of 61 sentences (5%) | 182 -> 94 words | ..."

    kd_summary_free(r); kd_free(s);
    return 0;
}
```

Runnable versions live in [`examples/`](examples): `01_summarize.kc`, `02_train.kc`, `03_session.kc`.

<img src="assets/divider.svg" alt="" width="100%">

<a id="configuration"></a>
<h2><img src="assets/icons/sparkle.svg" width="32" height="32" align="absmiddle" alt=""> Configuration</h2>

### `kd_cfg_default() -> KdCfg`

Returns a config with the defaults below. A `KdCfg` is a plain struct that you copy and change. Every summarize call takes a
pointer to its own, so one summarizer can serve many configurations.

**Length.** The first non-zero of `nwords`, `nsent`, else `ratio` decides how long the summary is.

| Field | Type | Default | Meaning |
|---|---|---|---|
| `ratio` | float | `0.2` | Fraction of the usable sentences to keep. |
| `nsent` | int | `0` | Exactly this many sentences (fewer if near-duplicates are skipped). |
| `nwords` | int | `0` | Stop once the chosen sentences reach about this many words. |
| `min_sent`, `max_sent` | int | `1`, `12` | Bounds for `ratio` mode. |

**Scoring and selection**

| Field | Type | Default | Meaning |
|---|---|---|---|
| `model_weight` | float | `0.65` | Blend of neural score and heuristic score (only with a trained model). |
| `mmr_lambda` | float | `0.72` | Relevance versus redundancy in selection; `1` ignores redundancy. |
| `embed_weight` | float | `0.3` | Share of the learned embedding in sentence similarity. |
| `tau`, `damping`, `iters` | float, float, int | `0.15`, `0.85`, `30` | TextRank sharpness, damping and power iterations. |
| `min_rel` | float | `0.12` | `by_section` mode: skip sentences scoring below this (0..1). |
| `min_words`, `max_words` | int | `4`, `90` | Sentences outside this range are never selected. |
| `chunk` | int | `700` | Sentences scored per pass; longer documents use map-reduce. |

**Modes**

| Field | Type | Default | Meaning |
|---|---|---|---|
| `by_section` | bool | `false` | Spread the budget over the document's sections. |
| `query` | `*u8` | `null` | Focus the summary on this question or topic. The pointer must stay valid during the call; the library does not copy it. |
| `query_weight` | float | `0.6` | How strongly the query steers ranking. |
| `compress` | bool | `false` | Trim filler phrases and parentheticals from chosen sentences. |

**Output**

| Field | Type | Default | Meaning |
|---|---|---|---|
| `style` | int | `KD_STYLE_PARAGRAPH` | `KD_STYLE_*` |
| `format` | int | `KD_OUT_TEXT` | `KD_OUT_*` |
| `keywords` | int | `0` | How many key terms to report (`0` = none). |
| `show_title` | bool | `true` | Print the document title above the summary. |
| `device` | int | `0` | `KD_DEV_*`. Used by the CLI; the library takes the device from `kd_new`. |

### Parsing helpers

| Function | Returns |
|---|---|
| `kd_style_name(s: int) -> *u8` | `"paragraph"`, `"bullets"`, `"numbered"` or `"tldr"`. |
| `kd_style_parse(s: *u8) -> int` | `KD_STYLE_*` for a name (`paragraph`/`para`/`text`, `bullets`/`bullet`, `numbered`/`list`, `tldr`), or `-1`. |
| `kd_format_parse(s: *u8) -> int` | `KD_OUT_*` for `text`/`txt`, `md`/`markdown`, `json`, or `-1`. |

<img src="assets/divider.svg" alt="" width="100%">

<a id="summarizing"></a>
<h2><img src="assets/icons/document.svg" width="32" height="32" align="absmiddle" alt=""> Summarizing</h2>

### The summarizer

```kingcobra
fn kd_new(device: int, model_path: *u8) -> *KdSummarizer
fn kd_free(s: *KdSummarizer)
fn kd_set_model(s: *KdSummarizer, m: *KdModel)
fn kd_is_trained(s: *KdSummarizer) -> bool
```

`kd_new` opens the compute device and loads a model. Pass `null` (or an empty string) for the built-in untrained model, which
summarizes with TextRank and the hand-made salience score only. It returns `null` if the model file cannot be loaded. The
summarizer's fields you will use are `s->dev` (the device), `s->model` and `s->cfg` (the defaults the CLI uses).

`kd_set_model` replaces the model; the summarizer takes ownership and frees the old one.

### Producing a summary

```kingcobra
fn kd_summarize_file(s: *KdSummarizer, path: *u8, cfg: *KdCfg) -> *KdSummary
fn kd_summarize_text(s: *KdSummarizer, name: *u8, text: *u8, fmt: int, cfg: *KdCfg) -> *KdSummary
fn kd_summarize(s: *KdSummarizer, doc: *KdDoc, cfg: *KdCfg) -> *KdSummary
```

| Function | Use it when |
|---|---|
| `kd_summarize_file` | You have a `.txt` or `.md` path. |
| `kd_summarize_text` | You have the text in memory. `name` labels it, `fmt` is `KD_FMT_TXT` or `KD_FMT_MD`. The text is copied. |
| `kd_summarize` | You already parsed a `KdDoc` and want several summaries of it (different configs, queries). |

All three return `null` on error, and the result is yours to free with `kd_summary_free`.

```kingcobra
// ask a question of an in-memory note, get JSON back
var cfg = kd_cfg_default();
cfg.query = "what limits solar power?"; cfg.format = KD_OUT_JSON; cfg.nsent = 2;
let r = kd_summarize_text(s, "note.txt", note_text, KD_FMT_TXT, &cfg);
```

### `KdSummary`

| Field | Type | Meaning |
|---|---|---|
| `text` | `*u8` | The rendered summary in the style and format of the config. |
| `texts` | `Vec<*u8>` | The chosen sentences as shown (compressed when requested), in document order. |
| `ids` | `Vec<int>` | Indices of the chosen sentences in `doc->sents`, in document order. |
| `rel` | `Vec<float>` | Relevance of each chosen sentence, 0..1. |
| `keywords` | `Vec<*u8>` | Key terms (when `cfg.keywords > 0`). |
| `doc` | `*KdDoc` | The document that was summarized. |
| `n_usable` | int | Sentences that were long enough and not too long. |
| `words_in`, `words_out` | int | Word counts before and after. |
| `chunks` | int | Scoring passes used (above 1 means map-reduce ran). |
| `secs` | float | Wall time. |
| `backend` | `*u8` | `"host (no GPU in use)"` or the GPU description. |
| `model_name`, `trained` | `*u8`, bool | The model that scored the sentences. |
| `query` | `*u8` | The query used, or `null`. |

### Helpers

| Function | Description |
|---|---|
| `kd_summary_stats(r) -> *u8` | One line, for example `5 of 61 sentences (8%) \| 182 -> 94 words \| 0.04 s \| host`. New string. |
| `kd_render(r, cfg)` | Rebuild `r->text`, `r->texts` and `r->words_out` in another style or format without re-scoring. |
| `kd_best_index(r) -> int` | Index (into `r->ids`) of the single most relevant chosen sentence. |
| `kd_keywords(doc, n, out: *Vec<*u8>)` | The `n` most characteristic terms: stemmed TF-IDF plus frequent two-word phrases. Free with `kd_free_strings`. |
| `kd_compress(t: *u8) -> *u8` | Drop leading connectives ("Moreover, "), parentheticals and intensifiers. New string. |
| `kd_summary_free(r)` | Release a summary. |

<img src="assets/divider.svg" alt="" width="100%">

<a id="documents"></a>
<h2><img src="assets/icons/folder.svg" width="32" height="32" align="absmiddle" alt=""> Documents</h2>

```kingcobra
fn kd_doc_load(path: *u8) -> *KdDoc
fn kd_doc_from_text(name: *u8, text: *u8, fmt: int) -> *KdDoc
fn kd_format_of(path: *u8) -> int
fn kd_doc_usable(d: *KdDoc, minw: int) -> int
fn kd_doc_text_of(d: *KdDoc, i: int) -> *u8
fn kd_doc_free(d: *KdDoc)
```

`kd_doc_load` reads `.txt` and `.md` files and returns `null` for unreadable or unsupported ones. Recognised extensions:
`txt`, `text`, `md`, `markdown`, `mdown`, `mkd`; files with no extension, or `log`, `rst`, `out`, are read as plain text.
`kd_doc_from_text` copies the text. `kd_format_of` returns `KD_FMT_TXT` or `KD_FMT_MD` for a path.
`kd_doc_usable(d, minw)` counts sentences with at least `minw` words.

Markdown front matter is read, code fences and tables are skipped (counted in `ncode`), and inline syntax is stripped; bold
text marks a sentence as emphasised.

### `KdDoc`

| Field | Meaning |
|---|---|
| `name`, `path`, `title` | Source name, path (if any) and the document title. |
| `fmt` | `KD_FMT_TXT` or `KD_FMT_MD`. |
| `sents` | `Vec<KdSent>`: every sentence in document order. |
| `sections` | `Vec<KdSection>`: `{title, level, first, count}`. |
| `nblocks`, `nwords`, `nchars`, `ncode` | Paragraph / list-item count, words, characters, skipped code blocks. |

### `KdSent`

| Field | Meaning |
|---|---|
| `text` | The sentence. |
| `nwords` | Word count. |
| `section` | Index into `doc->sections`. |
| `block`, `pos_in_block` | Paragraph (or list item) number and position inside it. |
| `kind` | `KD_K_PARA`, `KD_K_LIST` or `KD_K_QUOTE`. |
| `emph` | `1` when the source marked it (bold in Markdown). |

```kingcobra
let d = kd_doc_load("report.md");
for i in 0..r->ids.n {                          // r from kd_summarize(s, d, &cfg)
    let sent = d->sents.p[r->ids.p[i]];
    println(d->sections.p[sent.section].title, ":", sent.text);
}
kd_doc_free(d);
```

<img src="assets/divider.svg" alt="" width="100%">

<a id="models"></a>
<h2><img src="assets/icons/network.svg" width="32" height="32" align="absmiddle" alt=""> Models</h2>

A `KdModel` holds KDAI-Net's parameters on the host: `E` (V×D), `W1` (D×H), `U1` (K×H), `b1`, `w2`, `b2`, plus metadata
(`trained`, `epochs`, `docs`, `sents`, `val_r1`, `name`).

| Function | Description |
|---|---|
| `kd_model_new(V, D, H, seed) -> *KdModel` | Fresh random model. `trained` stays `0` until the trainer has run. |
| `kd_model_load(path) -> *KdModel` | Load a `.kdm` file (checksummed). `null` on error. |
| `kd_model_save(m, path) -> bool` | Save a `.kdm` file. |
| `kd_model_set_name(m, name)` | Set the name (up to 63 characters) stored in the file. |
| `kd_model_describe(m) -> *u8` | One line: name, sizes, parameters, training summary. New string. |
| `kd_model_nparams(m) -> int` | `V·D + D·H + K·H + 2H + 1`. About 102k at the defaults. |
| `kd_model_hash(m) -> int` | Checksum of the parameters. |
| `kd_model_free(m)` | Release. |

```kingcobra
let s = kd_new(KD_DEV_AUTO, "my.kdm");        // load at creation ...
// ... or inspect one directly:
let m = kd_model_load("my.kdm");
println(kd_model_describe(m));                // name my | buckets 2048 | embed 48 | hidden 64 | params 102401 | ...
kd_model_free(m);
```

### Device-side network (advanced)

`kd_net_of(s)` returns the summarizer's `*KdNet`, the model uploaded to the device. `kd_net_forward(n, X, F, cnt, p, Z)` scores
`cnt` rows (dense hashed features `X` of `cnt×V`, hand features `F` of `cnt×K`) and writes probabilities to `p` and, optionally,
embeddings to `Z`. After training on the device, `kd_net_sync_host(n)` copies parameters back to the host model. Most programs
never call these.

<img src="assets/divider.svg" alt="" width="100%">

<a id="training"></a>
<h2><img src="assets/icons/train.svg" width="32" height="32" align="absmiddle" alt=""> Training and evaluation</h2>

### Training data

```kingcobra
fn kd_collect_pairs(path: *u8, out: *Vec<KdPair>, pseudo: bool) -> int
```

Fills `out` with `KdPair { doc, ref }` entries and returns how many it found (`<= 0` means nothing usable).

- A **directory**: `name.md` or `name.txt` next to `name.summary.txt` (or `.summary.md`, `.ref.txt`).
- A **manifest**: a tab- or comma-separated file with lines `doc<TAB>summary`, paths relative to the manifest.
- With `pseudo = true` references are not required, and the model learns to reproduce the heuristic salience instead.

### Training

```kingcobra
fn kd_train_defaults() -> KdTrainCfg
fn kd_train(s: *KdSummarizer, pairs: *Vec<KdPair>, tc: *KdTrainCfg, out: *KdTrainResult) -> bool
```

`kd_train` trains on the summarizer's device. On success the summarizer **holds the new trained model** (save it with
`kd_model_save`). It returns `false` and sets `kd_error()` when there is nothing to learn from.

**`KdTrainCfg`** (defaults from `kd_train_defaults()`)

| Field | Default | Meaning |
|---|---|---|
| `epochs` | `40` | Maximum epochs. |
| `batch` | `64` | Sentences per optimisation step. |
| `patience` | `8` | Stop after this many epochs without validation improvement. |
| `lr`, `wd` | `0.01`, `1e-4` | Adam learning rate and weight decay. |
| `val_frac` | `0.2` | Share of documents held out for validation. Used only with 12 or more documents. |
| `V`, `D`, `H` | `2048`, `48`, `64` | Hash buckets, embedding size, hidden size of a fresh model. |
| `seed` | `17` | Random seed (initialisation and shuffling). |
| `pseudo` | `false` | Distil the heuristic salience; no references needed. |
| `fresh` | `false` | Ignore an already trained model and start from random weights. |
| `verbose` | `true` | Print a progress line per epoch. |

**`KdTrainResult`**

| Field | Meaning |
|---|---|
| `epochs`, `best_epoch` | Epochs run, and the epoch whose weights were kept. |
| `train_loss` | Final weighted binary cross-entropy. |
| `val_r1` | ROUGE-1 F1 on the validation split at the best epoch. |
| `base_r1`, `final_r1` | ROUGE-1 F1 before and after training. |
| `on_train` | `true` when no validation split existed, so the figures measure *fit*, not generalisation. |
| `docs`, `sents`, `secs` | Documents, sentences and time. |

```kingcobra
var pairs: Vec<KdPair>;
if kd_collect_pairs("corpus", &pairs, false) <= 0 { println("no training pairs"); return 1; }

var tc = kd_train_defaults();
tc.epochs = 40; tc.V = 1024; tc.D = 32; tc.H = 32;       // a small net for a small corpus
var res: KdTrainResult;
if !kd_train(s, &pairs, &tc, &res) { println("training failed:", kd_error()); return 1; }

kd_model_set_name(s->model, "my-model");
kd_model_save(s->model, "my.kdm");
```

### Learning from feedback

```kingcobra
fn kd_learn_feedback(s: *KdSummarizer, doc: *KdDoc, ids: *int, labels: *float, n: int, steps: int, lr: float) -> float
```

Fine-tunes on explicit judgements: sentences in `ids` (document sentence indices) with `labels` `1.0` (liked) or `0.0` (disliked);
the rest of the document is ignored. A few Adam steps at a small learning rate; the summarizer keeps the updated model.
Returns the final loss, or `-1` on error. For session-based feedback use [`kd_sess_learn`](#sessions).

### Evaluation

```kingcobra
fn kd_eval(s: *KdSummarizer, docs: *Vec<*KdDoc>, refs: *Vec<*u8>, cfg: *KdCfg) -> KdEval
fn kd_rouge(cand: *u8, ref: *u8) -> KdRouge
```

`kd_eval` returns the mean ROUGE (`r1`, `r2`, `rl`, plus `docs`) of the summarizer's output, with each summary as long as its
reference. `kd_rouge` scores one candidate against one reference and returns `KdRouge { r1, r2, rl, p1, rec1 }`: F1 scores for
unigrams, bigrams and longest common subsequence, plus unigram precision and recall.

<img src="assets/divider.svg" alt="" width="100%">

<a id="sessions"></a>
<h2><img src="assets/icons/session.svg" width="32" height="32" align="absmiddle" alt=""> Sessions</h2>

A `KdSession` holds several documents, a current document, its own `KdCfg` (`se->cfg`), the history of summaries, and your
feedback. Sessions are stored in `$KDAI_HOME/sessions/NAME.kds` (default `~/.kdocai`).

| Function | Description |
|---|---|
| `kd_sess_new(name) -> *KdSession` | New empty session. Names allow letters, digits, `-`, `_`, `.`, up to 64 characters, and may not start with `.`. |
| `kd_sess_name_ok(name) -> bool` | Check a name. |
| `kd_sess_add_file(se, path) -> int` | Add a `.txt` / `.md` file. Returns its index, or `-1`. |
| `kd_sess_add_text(se, name, path, text, fmt) -> int` | Add a document by value. Returns its index. |
| `kd_sess_doc(se, i) -> *KdDoc` | The parsed document `i` (owned by the session; do not free). |
| `kd_sess_set_query(se, q)` | Set or clear (`null`) the standing focus. The session copies it. |
| `kd_sess_summarize(se, sm, cmd) -> *KdSummary` | Summarize the current document (`se->cur`) with the session's settings and record the turn. `cmd` is the label shown in history. Free the result with `kd_summary_free`. |
| `kd_sess_feedback(se, num, like) -> bool` | Judge sentence number `num` (1-based) of the last summary. `false` if there is no such sentence. |
| `kd_sess_learn(se, sm, steps, lr) -> int` | Fine-tune the model on all feedback in the session. Returns the number of judgements used, or `-1`. |
| `kd_sess_save(se) -> bool` | Write the session file. |
| `kd_sess_load(ref) -> *KdSession` | Load by name, or by path (anything containing `/` or ending in `.kds`). `null` with `kd_error()` such as `no such session: NAME`. |
| `kd_sess_list(out: *Vec<*u8>) -> int` | Names of saved sessions, sorted. Returns the count. |
| `kd_sess_delete(name) -> bool` | Remove a saved session. |
| `kd_sess_export(se) -> *u8` | A Markdown transcript. New string. |
| `kd_sess_free(se)` | Release. |

```kingcobra
let se = kd_sess_new("thesis");
kd_sess_add_file(se, "chapter1.md");
kd_sess_add_file(se, "chapter2.md");
se->cur = 0; se->cfg.nsent = 3;

var r = kd_sess_summarize(se, s, "summarize");
for i in 0..r->texts.n { println("[", i + 1, "]", r->texts.p[i]); }
kd_summary_free(r);

kd_sess_feedback(se, 1, true);                       // liked sentence 1
kd_sess_feedback(se, 3, false);                      // not sentence 3
kd_sess_learn(se, s, 40, 0.01);

se->cfg.nsent = 5;                                   // "more"
kd_sess_set_query(se, "risks for astronauts");       // "ask"
r = kd_sess_summarize(se, s, "ask: risks for astronauts");
kd_summary_free(r);

kd_sess_save(se);
let again = kd_sess_load("thesis");                  // later, maybe in another process
```

<img src="assets/divider.svg" alt="" width="100%">

<a id="compute"></a>
<h2><img src="assets/icons/gpu.svg" width="32" height="32" align="absmiddle" alt=""> Compute layer</h2>

A thin wrapper over [KGPU](https://github.com/DivyanshuSinha136/KGPU) that falls back to host loops, so the same code runs with
or without a GPU. You rarely need it directly, but it is public and handy for custom scoring.

### Devices

| Function | Description |
|---|---|
| `kd_dev_open(pref) -> *KdDev` | Open a device (`KD_DEV_*`). `dev->gpu` is `true` when KGPU kernels will run. |
| `kd_dev_close(d)` | Release the device. |
| `kd_dev_name(d) -> *u8` | Human-readable device name. |
| `kd_dev_sync(d)` | Wait for queued device work. |

### Matrices (`KdMat`, row-major `float`)

| Function | Description |
|---|---|
| `kd_mat_new(d, r, c)`, `kd_mat_from(d, src, r, c)` | Allocate zeroed, or from host floats. |
| `kd_mat_set(m, src)`, `kd_mat_get(m, dst)`, `kd_mat_host(m)` | Upload, download, or get a fresh host copy (`free()` it). |
| `kd_mat_fill(m, v)`, `kd_mat_copy(dst, src)`, `kd_mat_free(m)` | Fill, copy, release. |

### Operations

| Function | Computes |
|---|---|
| `kd_gemm(C, A, B, ta, tb, alpha, beta, bias)` | `C = alpha·op(A)·op(B) + beta·C (+ bias row)`. `ta`, `tb` = `1` to transpose. `bias` may be `null`. |
| `kd_unary(op, out, x)` | `KD_U_RELU`, `_SIGMOID`, `_SIGN`, `_SQRT`, `_SQUARE`, `_RECIP`, `_EXP`, `_TANH`, element-wise. |
| `kd_binary(op, out, x, y)` | `KD_B_ADD`, `_SUB`, `_MUL`, `_DIV`, element-wise. |
| `kd_scale_add(out, x, s, t)` | `out = x·s + t`. |
| `kd_axpy(y, x, alpha)` | `y += alpha·x`. |
| `kd_softmax_rows(out, x, scale)` | Row-wise softmax of `x·scale`. |
| `kd_colsum(out, x)` | Column sums into a 1×c matrix. |
| `kd_sum(x)`, `kd_dot(x, y)` | Reductions to a single float. |

```kingcobra
let dev = kd_dev_open(KD_DEV_AUTO);
var a: f32[4]; var b: f32[4]; var c: f32[4];
a[0]=1.0; a[1]=2.0; a[2]=3.0; a[3]=4.0;  b[0]=5.0; b[1]=6.0; b[2]=7.0; b[3]=8.0;

let A = kd_mat_from(dev, &a[0], 2, 2);
let B = kd_mat_from(dev, &b[0], 2, 2);
let C = kd_mat_new(dev, 2, 2);
kd_gemm(C, A, B, 0, 0, 1.0, 0.0, null);
kd_mat_get(C, &c[0]);                       // c = 19 22 43 50

kd_mat_free(A); kd_mat_free(B); kd_mat_free(C); kd_dev_close(dev);
```

### Analysis (advanced)

`kd_analyze(dev, doc, from, to, V, cfg)` and `kd_analyze_ids(dev, doc, ids, nids, V, cfg)` build a `*KdAn`: sparse hashed TF-IDF
rows, the sentence similarity matrix, TextRank scores, 14 features per sentence and the relevance signals. The expensive steps
run on `dev`. `kd_usable_ids` lists the sentences that pass the length limits. `kd_relevance`, `kd_target_count` and `kd_mmr`
turn an analysis into a selection: final relevance 0..1, how many sentences a config calls for, and greedy MMR selection under a
sentence or word budget. `kd_score_ids(s, doc, ids, n, cfg)` runs analysis plus neural scoring. Free analyses with `kd_an_free`.

<img src="assets/divider.svg" alt="" width="100%">

<a id="text-utilities"></a>
<h2><img src="assets/icons/code.svg" width="32" height="32" align="absmiddle" alt=""> Text utilities</h2>

| Function | Description |
|---|---|
| `kd_split_sentences(text, out) -> int` | Split running text into sentences. Handles abbreviations (`Dr.`), initials, decimals and quotes. Appends new strings to `out`; returns the count. |
| `kd_tokenize(text, out, drop_stop, stem) -> int` | Lower-case word tokens, apostrophes dropped, hyphens split. Returns how many were added. |
| `kd_content_tokens(text, out) -> int` | Tokens with stop words removed and stemmed. |
| `kd_stem_word(w) -> *u8` | Conservative stemmer (plural, `-ed`, `-ing`, `-ly`). New string. |
| `kd_is_stop(w) -> bool` | Is `w` an English stop word? |
| `kd_normalize(t) -> *u8` | Replace curly quotes, dashes, ellipses, bullets and non-breaking spaces with ASCII. New string. |
| `kd_free_strings(v)` | Free every string in a `Vec<*u8>` filled by the functions above. |

KDocAI's text processing is English-oriented: stop words, the stemmer and the cue phrases assume English.

<img src="assets/divider.svg" alt="" width="100%">

<a id="output-formats"></a>
<h2><img src="assets/icons/package.svg" width="32" height="32" align="absmiddle" alt=""> Output formats</h2>

`r->text` follows `cfg.format`:

| Format | Content |
|---|---|
| `KD_OUT_TEXT` | Title (underlined with `=`, unless `show_title` is `false`), the summary in the chosen style, then `Keywords: ...` if requested. |
| `KD_OUT_MD` | The same in Markdown: `# Title`, the summary, `**Keywords:**`. With `by_section`, one `##` heading per section that has selected sentences. |
| `KD_OUT_JSON` | One JSON object, described below. |

### JSON shape

```json
{
  "title": "The Rise of Solar Power",
  "source": "corpus/solar.md",
  "type": "md",
  "sentences_total": 15,
  "sentences_usable": 15,
  "sentences_selected": 1,
  "words_in": 197,
  "words_out": 17,
  "compression": 0.0863,
  "chunks": 1,
  "seconds": 0.0034,
  "backend": "host (no GPU in use)",
  "model": "builtin-untrained",
  "trained": false,
  "summary": "Countries from China to Brazil installed record numbers of panels on rooftops and in large solar farms.",
  "points": [
    {"index": 2, "score": 1.0000, "section": "The Rise of Solar Power", "text": "Countries from China to ..."}
  ],
  "keywords": ["solar", "produce power"]
}
```

`points[].index` is the sentence's index in `doc->sents`; `score` is its relevance (0..1). `seconds` and `backend` vary by run.

### File formats

- **`.kdm` model:** a binary file with a header, the dimensions, training metadata, the parameters and a checksum. `kd_model_load`
  rejects a file that is truncated or fails the check.
- **`.kds` session:** a tab-separated text file with the settings, documents, history and feedback. See
  [`docs/KDocAI.md`](docs/KDocAI.md) for the full layouts.

<img src="assets/divider.svg" alt="" width="100%">

<div align="center">

[README](README.md) · [Full design notes](docs/KDocAI.md) · [Changelog](CHANGELOG.md) · [MIT License](LICENSE)

</div>

<br>

<img src="assets/footer.svg" alt="KDocAI. Made by Divyanshu Sinha. MIT License." width="100%">
