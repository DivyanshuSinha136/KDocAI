<div align="center">

<img src="assets/banner.svg" alt="KDocAI: a trainable document summarizer for TXT and Markdown" width="100%">

<br>

[![Version](https://img.shields.io/badge/version-1.0.0-14b8a6?style=flat-square)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/license-MIT-f59e0b?style=flat-square)](LICENSE)
[![KingCobra](https://img.shields.io/badge/KingCobra-2.10.2-3b82f6?style=flat-square)](https://github.com/DivyanshuSinha136)
[![KGPU](https://img.shields.io/badge/KGPU-2.3.0-8b5cf6?style=flat-square)](https://github.com/DivyanshuSinha136/KGPU)
[![Platform](https://img.shields.io/badge/tested-Linux%20%C2%B7%20Windows-64748b?style=flat-square)](#testing)
[![GPU](https://img.shields.io/badge/GPU-tested%20on%20real%20hardware-8b5cf6?style=flat-square)](#testing)
[![Offline](https://img.shields.io/badge/runs-100%25%20offline-14b8a6?style=flat-square)](#about)

**Fast, predictable, offline summaries of your documents. No cloud, no tokens, no surprises.**

[Quick start](#quick-start) ·
[Install as a library](#library) ·
[Usage](#usage) ·
[How it works](#how-it-works) ·
[Training](#training) ·
[Library](#library) ·
[Layout](#layout) ·
[Limits](#limits)

</div>

<img src="assets/divider.svg" alt="" width="100%">

<a id="about"></a>
<h2><img src="assets/icons/sparkle.svg" width="32" height="32" align="absmiddle" alt=""> About</h2>

**KDocAI (KDAI)** is a compact, **extractive** summarizer for **TXT** and **Markdown**. It picks the sentences that best
represent a document and returns them in order. It never invents new sentences, so every line of output is something your
document actually said.

A small neural scorer, **KDAI-Net**, decides which sentences matter. You can train it on your own
(document, reference summary) pairs. Every heavy step is expressed as a [KGPU](https://github.com/DivyanshuSinha136/KGPU) matrix
operation: similarity matrices, TextRank, the network's forward and backward passes, and Adam. With no GPU present, the same code
runs on host loops and gives the same results.

| | |
|---|---|
| <img src="assets/icons/document.svg" width="40" alt=""> | **Structure-aware.** Headings, paragraphs, lists, quotes and emphasis are parsed and used as ranking signals. |
| <img src="assets/icons/gpu.svg" width="40" alt=""> | **Accelerated.** KGPU runs the analysis and training on Vulkan, OpenCL, Metal, CUDA or Direct3D 12, with a CPU fallback. |
| <img src="assets/icons/network.svg" width="40" alt=""> | **Trainable.** About 100k parameters by default; learn from reference summaries, pseudo-labels, or `like` / `dislike` feedback. |
| <img src="assets/icons/session.svg" width="40" alt=""> | **Conversational.** Persistent sessions with `more`, `shorter`, `ask`, and `focus` follow-ups. |
| <img src="assets/icons/terminal.svg" width="40" alt=""> | **Scriptable.** A `kdai` command line (pipes, JSON output, stable exit codes) and a `kd_*` library API. |
| <img src="assets/icons/shield.svg" width="40" alt=""> | **Private.** Nothing leaves your machine. |

**What it is not:** a billion-parameter generative language model. It does not paraphrase or write prose. It is a fast, offline,
inspectable tool for pulling out what a document already says.

<img src="assets/divider.svg" alt="" width="100%">

<a id="quick-start"></a>
<h2><img src="assets/icons/rocket.svg" width="32" height="32" align="absmiddle" alt=""> Quick start</h2>

### Requirements

- The **KingCobra compiler `kcs` 2.10.2** (or newer) on your `PATH`.
- For a `kcs build`: network access to GitHub on the first build only. `kcs` fetches KGPU and pins it in `kcs.lock`.
- A GPU is optional. KDocAI works without one, and the KGPU path has been tested on a real GPU.

### Build

```sh
kcs build --release          # fetches KGPU 2.3.0, writes build/release/kdocai
```

or, fully offline with the KGPU copy bundled in `deps/kgpu`:

```sh
./build.sh                   # writes ./kdai
```

> **Binary name.** `kcs build` produces `kdocai` (the package name); `build.sh` produces `kdai`. The tool calls itself `kdai`
> everywhere. Examples below use `kdai`. Put either binary on your `PATH` under that name, or substitute it.

### Try it

```sh
kdai corpus/solar.md                         # a 20% summary of a bundled sample
kdai info                                    # versions and the compute device in use
```

```text
$ kdai corpus/solar.md -n 2 --style bullets -k 4 --stats
The Rise of Solar Power
=======================

- Solar power has become the fastest growing source of electricity in the world.
- Countries from China to Brazil installed record numbers of panels on rooftops and in large solar farms.

Keywords: solar, produce power, electricity, panels
2 of 15 sentences | 197 -> 30 words (15%) | 0.001 s | host (no GPU in use)
```

Run without installing: `kcs run --release -- corpus/solar.md -n 3`.

<img src="assets/divider.svg" alt="" width="100%">

<a id="usage"></a>
<h2><img src="assets/icons/terminal.svg" width="32" height="32" align="absmiddle" alt=""> Usage</h2>

`kdai [command] [options] [files]`. A bare file name means `summarize`. Use `-` to read standard input.

```sh
kdai notes.txt -n 3 --style bullets -k 6     # 3 sentences, as bullets, plus 6 key terms
kdai report.md -q "budget risks" --stats     # focus the summary on a question
kdai report.md -s -f md -o summary.md        # one slice per heading, Markdown output
kdai report.md -f json                       # machine-readable output
cat article.txt | kdai - -w 80               # from stdin, about 80 words
kdai keywords report.md                      # only the key terms

kdai train corpus -o my.kdm                  # train on name.md + name.summary.txt pairs
kdai eval  corpus -m my.kdm                  # ROUGE-1/2/L: heuristics vs. lead vs. model
kdai repl --session thesis                   # interactive, persistent session
```

### Commands

| Command | What it does |
|---|---|
| `summarize <file...>` | Summarize `.txt` / `.md` documents (default command). |
| `keywords <file...>` | List the key terms (unigrams and two-word phrases). |
| `repl` | Interactive mode: load, summarize, refine, give feedback, learn. |
| `train <dir\|manifest>` | Train a model on documents with reference summaries (or `--pseudo`). |
| `eval <dir\|manifest>` | ROUGE scores of the heuristics and of a model. |
| `session <sub>` | `list`, `show NAME`, `delete NAME`, `export NAME [FILE]`. |
| `model info <file>` | Describe a `.kdm` model file. |
| `info` / `bench` / `version` / `help [command]` | Environment, timings, version, help. |

### Common options

| Option | Meaning |
|---|---|
| `-r, --ratio R` | Fraction of usable sentences to keep (default `0.2`, bounded to 1..12 sentences). |
| `-n, --sentences N` | Exactly *N* sentences. |
| `-w, --words N` | Stop at about *N* words. |
| `--style S` | `paragraph` · `bullets` · `numbered` · `tldr` |
| `-f, --format F` | `text` · `md` · `json` |
| `-q, --query TEXT` | Focus on a question or topic. |
| `-s, --by-section` | Spread the budget over headings; sections with nothing relevant are skipped. |
| `-c, --compress` | Drop leading connectives, parentheticals and intensifiers. |
| `-k, --keywords N` | Also list *N* key terms. |
| `--lambda L` | MMR relevance/redundancy trade-off, 0..1 (default `0.72`). |
| `--weight W` | Blend of the neural score with the heuristic when a model is loaded (default `0.65`). |
| `--chunk N` | Sentences scored per pass before map-reduce (default `700`). |
| `-m, --model FILE` | Use a trained model (or set `$KDAI_MODEL`). |
| `-d, --device D` | `auto` (KGPU on a real GPU, host loops otherwise) · `gpu` · `cpu` |
| `-S, --session NAME` | Record the work in a persistent session. |
| `-o, --out FILE` · `--stats` · `--no-title` · `--no-color` | Output controls. |

**Exit codes:** `0` success · `1` runtime error · `2` usage error.

### Environment

| Variable | Purpose |
|---|---|
| `KDAI_MODEL` | Default trained model (`.kdm`). |
| `KDAI_HOME` | Where sessions live (default `~/.kdocai`). |
| `KCS_FLAGS` | Extra compiler flags, for example `--check` when running tests. |

<img src="assets/divider.svg" alt="" width="100%">

<a id="how-it-works"></a>
<h2><img src="assets/icons/gear.svg" width="32" height="32" align="absmiddle" alt=""> How it works</h2>

```mermaid
flowchart LR
    A["TXT / Markdown"] --> B["Parse<br/>sentences + structure"]
    B --> C["Analyse on device<br/>TF-IDF, similarity, TextRank"]
    C --> D["Score<br/>KDAI-Net + heuristics"]
    D --> E["Select<br/>MMR under a budget"]
    E --> F["Render<br/>text / md / json"]
```

1. **Load.** `.txt` and `.md` become sentences with structure (sections, paragraphs, lists, quotes, emphasis).
2. **Analyse on the device.** Hashed unigram + bigram TF-IDF vectors; similarity `X·Xᵀ`; TextRank by power iteration on a
   softmax-normalised similarity graph; relevance to the document centroid, its headings and your query.
3. **Score.** 14 hand-made features and the sentence embedding feed KDAI-Net (`embedding → ReLU hidden → sigmoid`), blended with a
   heuristic salience score. Without a trained model the heuristic alone is used.
4. **Select.** MMR (relevance minus redundancy) under a sentence, ratio or word budget; per-section budgets are optional.
   Near duplicates (similarity above 0.82 to a chosen sentence) are skipped, so a request for *N* sentences can return fewer on
   repetitive text. Sentences under 4 or over 90 words are never selected.
5. **Long documents.** Scored in chunks (`--chunk`), then the best candidates are re-analysed together (map-reduce), so memory
   stays bounded.
6. **Render.** Text, Markdown or JSON; paragraph, bullets, numbered or TL;DR; optional light compression and keywords.

### KDAI-Net

For sentence *i*: `x_i` is the L2-normalised hashed TF-IDF vector (V buckets), `f_i` is the 14-value feature row.

```text
z_i = x_i · E
h_i = relu(z_i · W1 + f_i · U1 + b1)
p_i = sigmoid(h_i · w2 + b2)
```

Defaults are V = 2048, D = 48, H = 64, which is about 102k parameters. The bundled demo model uses V = 1024, D = 32, H = 32
(34,305 parameters). Training minimises weighted binary cross-entropy with Adam; the gradients are derived by hand and computed
with `gemm`, element-wise maps and column sums on the device. Full details are in [`docs/KDocAI.md`](docs/KDocAI.md).

<img src="assets/divider.svg" alt="" width="100%">

<a id="training"></a>
<h2><img src="assets/icons/train.svg" width="32" height="32" align="absmiddle" alt=""> Training</h2>

```sh
kdai train DIR -o model.kdm [--epochs 60] [--dim 48] [--hidden 64] [--buckets 2048] [--lr 0.01] [--batch 64]
kdai train DIR --pseudo ...        # no references: distil the heuristic salience
kdai train DIR -m model.kdm ...    # continue training an existing model (--fresh to restart)
```

`DIR` holds `name.md` or `name.txt` next to `name.summary.txt` (or `.summary.md`, `.ref.txt`). A tab- or comma-separated manifest
also works. Sentence targets are the share of each sentence covered by the reference (unigram + bigram), mixed with its rank in
the document.

- With **12 or more** documents, 20% are held out for validation and the best epoch is kept.
- With fewer, the report says it measures *fit*, not generalisation.
- In an interactive session you can also teach the model by hand: `like 2`, `dislike 4`, then `learn`.

### Evaluating

```text
$ kdai eval corpus -m models/kdai-demo.kdm
KDocAI evaluation | 10 documents | summaries as long as each reference
system                         ROUGE-1   ROUGE-2   ROUGE-L
heuristics (TextRank+features)    0.4125    0.1808    0.3249
lead (first sentences)          0.3893    0.1461    0.2592
model kdai-demo                 0.5481    0.3087    0.4623
```

> **Read this table carefully.** `kdai-demo.kdm` was trained on these same 10 documents, so its row shows *fit*, not
> generalisation. Leave-two-out cross-validation over them gave mean ROUGE-1 of 0.406 (model) vs 0.413 (heuristics) vs 0.389 (lead).
> That is no gain from so little data. The heuristics-only default is the sensible choice until you train on a real corpus.

<img src="assets/divider.svg" alt="" width="100%">

<a id="sessions"></a>
<h2><img src="assets/icons/session.svg" width="32" height="32" align="absmiddle" alt=""> Sessions</h2>

`kdai repl --session NAME` (or `--session NAME` on `summarize`) stores documents, settings, every summary and your feedback in
`~/.kdocai/sessions/NAME.kds`. Set `KDAI_HOME` to move it. Follow-ups build on the current document:

| Command | Effect |
|---|---|
| `more` / `shorter` | Longer or shorter summary of the current document. |
| `ask QUESTION` | Query-focused summary (plain text is treated as a question too). |
| `focus TEXT` / `unfocus` | Keep or drop a standing focus. |
| `style bullets`, `set ratio 0.3`, `keywords` | Change rendering and settings. |
| `like N` / `dislike N` / `learn` | Give feedback, then update the model from it. |
| `history`, `export FILE` | Review the turns; export a Markdown transcript. |

Manage stored sessions with `kdai session list | show | delete | export`. Session names allow letters, digits, `-`, `_`, `.`.

<img src="assets/divider.svg" alt="" width="100%">

<a id="library"></a>
<h2><img src="assets/icons/code.svg" width="32" height="32" align="absmiddle" alt=""> Library</h2>

### Install

Install KDocAI into the global `kcs` package store (`~/.kcs/packages`) straight from GitHub:

```sh
kcs install https://github.com/DivyanshuSinha136/KDocAI@1.0.0
```

KDocAI needs **KGPU** at import time, and `kcs install` does not pull in a package's dependencies, so install it as well:

```sh
kcs install github.com/DivyanshuSinha136/KGPU@2.3.0
```

Then `import "kdocai.kc";` works from any program (`kcs list` shows what is installed, and `kcs uninstall kdocai` removes it).
`@1.0.0` must match a git tag (`1.0.0` or `v1.0.0`) on the repository.

> **Prefer a project dependency?** Instead of installing globally, add KDocAI to your own `kcs.toml`. KGPU is resolved
> automatically from KDocAI's own manifest, and both are pinned in your `kcs.lock`:
>
> ```toml
> [dependencies]
> kdocai = "github.com/DivyanshuSinha136/KDocAI@1.0.0"
> ```

### Use

```kingcobra
import "kdocai.kc";

let s = kd_new(KD_DEV_AUTO, null);                 // KGPU if a GPU exists, host loops otherwise; or pass a .kdm path
var cfg = kd_cfg_default();
cfg.nsent = 3; cfg.style = KD_STYLE_BULLETS; cfg.keywords = 5;
let r = kd_summarize_file(s, "report.md", &cfg);   // null + kd_error() on failure
println(r->text);
kd_summary_free(r); kd_free(s);
```

All public names start with `kd_`. Functions never abort: they return `null`, `false` or a negative value, and `kd_error()` holds
the message. See [`examples/`](examples) (summarize, train, session) and [`docs/KDocAI.md`](docs/KDocAI.md) for the full API,
the `.kdm` and `.kds` file formats, and every config field.

<img src="assets/divider.svg" alt="" width="100%">

<a id="dependencies"></a>
<h2><img src="assets/icons/package.svg" width="32" height="32" align="absmiddle" alt=""> Project manifest and dependencies</h2>

The build is described by [`kcs.toml`](kcs.toml):

```toml
[package]
name = "kdocai"
version = "1.0.0"
kind = "exe"
entry = "cli/kdai.kc"

[dependencies]
kgpu = "github.com/DivyanshuSinha136/KGPU@2.3.0"
```

| Command | Does |
|---|---|
| `kcs build` | Debug build (`opt = 0`, symbols) into `build/debug/`. |
| `kcs build --release` | Release build (`opt = 1`, no symbols) into `build/release/`. |
| `kcs fetch` | Resolve and download dependencies, and update `kcs.lock`. |
| `kcs fetch --locked` | Fail if the lock file would change (good for CI). |
| `kcs vendor` | Copy dependencies into `vendor/` for offline builds. |
| `kcs tree` | Show the dependency tree. |

[`kcs.lock`](kcs.lock) pins KGPU by commit and by the SHA-256 of its files, so a moved tag or a tampered copy is refused.
Commit it. `KCS_OFFLINE=1` stops `kcs` from touching the network.

<img src="assets/divider.svg" alt="" width="100%">

<a id="testing"></a>
<h2><img src="assets/icons/check.svg" width="32" height="32" align="absmiddle" alt=""> Testing</h2>

```sh
kcs test                     # every file in tests/ that defines `fn main`, in its own process
kcs test --release           # the same, optimised
tests/run_all.sh             # the classic script (uses the KGPU copy in deps/kgpu)
```

**Verified on real hardware.** The suite passes on **Linux** and **Windows**, and the KGPU path has been run on a **real GPU**
(not only on KGPU's CPU interpreter). Run `kdai bench` on your own machine to see the speed-up for your device.

The suite has six test files: core logic, utilities, the compute layer, the model, a **KGPU-versus-host training parity** test, and
sessions. They pass on KGPU 2.3.0 in both the debug and release profiles. The parity test checks that the KGPU path and the host-loop path produce the
same numbers.

`KCS_FLAGS=--check tests/run_all.sh` adds runtime checks to the host-only tests. KGPU wraps integers on purpose inside its kernel
cache, so `--check` is only meaningful outside KGPU.

<img src="assets/divider.svg" alt="" width="100%">

<a id="layout"></a>
<h2><img src="assets/icons/folder.svg" width="32" height="32" align="absmiddle" alt=""> Layout</h2>

```text
kdocai.kc              umbrella import
kcs.toml, kcs.lock     manifest and pinned dependencies
cli/kdai.kc            command-line entry point
src/
  kdai_util.kc         vectors, strings, map, files, RNG        kdai_text.kc      tokenizer, stemmer, sentence splitter
  kdai_doc.kc          TXT / Markdown parsing                   kdai_compute.kc   KGPU + host matrix backend
  kdai_features.kc     analysis, TextRank, features             kdai_model.kc     KDAI-Net, .kdm files
  kdai_rank.kc         relevance, MMR                           kdai_rouge.kc     ROUGE-1/2/L
  kdai_summ.kc         summarizer, map-reduce, rendering        kdai_train.kc     GPU training, feedback learning
  kdai_session.kc      sessions                                 kdai_cli.kc       commands, interactive mode
corpus/                sample documents with reference summaries
models/                the demonstration model (kdai-demo.kdm)
examples/  tests/  docs/
deps/kgpu/             bundled KGPU 2.2.0, used by build.sh and tests/run_all.sh
assets/                README banner, divider, footer and icons (SVG)
```

<img src="assets/divider.svg" alt="" width="100%">

<a id="limits"></a>
<h2><img src="assets/icons/warning.svg" width="32" height="32" align="absmiddle" alt=""> Limits</h2>

Read these before you rely on KDocAI.

- **GPU coverage.** The KGPU path has been tested on a real GPU. That covers the device and backend it ran on, not every vendor
  and driver. KGPU also has a CPU interpreter for validation, which is slow by design. `kdai bench` reports the speed on your device.
- **Platforms.** Tested on Linux and Windows. The macOS file and terminal code paths are written but untested.
- **Model quality.** The demo model is trained on 10 tiny documents and is not general-purpose. The CLI ignores it unless you pass
  `--model` or set `KDAI_MODEL`. Train your own on a real corpus.
- **English-oriented.** Stop words, the stemmer and cue phrases assume English. Other languages work only through the
  language-neutral parts.
- **Extractive by design.** Output sentences are the document's own; `--compress` only trims filler.
- **Memory.** One analysis holds an S × S similarity matrix and an S × V dense block on the device. `--chunk` bounds S.

<img src="assets/divider.svg" alt="" width="100%">

<a id="contributing"></a>
<h2><img src="assets/icons/library.svg" width="32" height="32" align="absmiddle" alt=""> Contributing</h2>

Issues and pull requests are welcome.

1. Fork the repository and create a branch.
2. Make your change and add or update a test in `tests/`.
3. Run `kcs test` (and `kcs test --release`). Everything must pass.
4. Note user-visible changes in [`CHANGELOG.md`](CHANGELOG.md), then open a pull request.

<a id="license"></a>
<h2><img src="assets/icons/shield.svg" width="32" height="32" align="absmiddle" alt=""> License</h2>

[MIT](LICENSE) © Divyanshu Sinha

<br>

<img src="assets/footer.svg" alt="KDocAI. Made by Divyanshu Sinha. MIT License." width="100%">
