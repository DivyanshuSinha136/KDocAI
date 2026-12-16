# Models

`kdai-demo.kdm` is a **demonstration model**: 34k parameters trained for 34 epochs on the 10 tiny documents in `../corpus`.
It shows that training, saving and loading work; it is not a general-purpose model.  On documents it was not trained on it
performs about like the built-in heuristics (see the README), so the CLI does not use it unless you pass `--model` or set `KDAI_MODEL`.

Train your own on documents with reference summaries:

    kdai train my_corpus -o my.kdm --epochs 80
    kdai eval  my_heldout -m my.kdm
