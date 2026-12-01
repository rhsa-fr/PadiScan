"""Re-evaluate the frozen 1.200-image field test with the SHIPPING app pipeline.

Colab, after `cd Visikom`:
  !python tools/colab_reeval_1200.py --data-root /content/drive/MyDrive/padicheck/data_raw

Nothing about the pipeline is re-implemented here: tools/eval_app_parity.py owns
the CV gate, the MobileNetV2 float16 interpreter call, the image-package
resampler and the provenance hashes. This script only resolves the frozen list
against the raw images on disk, drives the loop, stamps the same provenance
columns and diffs the result against the old ROI+letterbox eval CSV.
"""
import argparse
import csv
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)

try:  # local / harness host
    import ai_edge_litert.interpreter  # noqa: F401
except ImportError:  # Colab ships TensorFlow instead; alias it under the same name
    try:
        import tensorflow as _tf
    except ImportError:
        sys.exit('butuh ai-edge-litert atau tensorflow: pip install ai-edge-litert')
    import types
    _interp = types.ModuleType('ai_edge_litert.interpreter')
    _interp.Interpreter = _tf.lite.Interpreter
    _pkg = types.ModuleType('ai_edge_litert')
    _pkg.interpreter = _interp
    sys.modules['ai_edge_litert'] = _pkg
    sys.modules['ai_edge_litert.interpreter'] = _interp

import eval_app_parity as ep

# Eval vocabulary: ep.CLASS_NAMES in the short form used by the old CSV and by
# the kaggle label mapping (same order as tools/test_external_benchmark.py).
SHORT_NAMES = ['Bacterial Leaf Blight', 'Brown Spot', 'Healthy', 'Leaf Blast',
               'Leaf Scald', 'Sheath Blight']
SHORT_OF = dict(zip(ep.CLASS_NAMES, SHORT_NAMES))

# Kaggle-style label -> the same short name, so ground truth from a
# 'label'-only list scores identically to a 'visikom_class' list.
KAGGLE_TO_CLASS = {
    'blast': 'Leaf Blast',
    'normal': 'Healthy',
    'bacterial_leaf_blight': 'Bacterial Leaf Blight',
    'brown_spot': 'Brown Spot',
}

DATA_ROOT_DEFAULT = '/content/drive/MyDrive/padicheck/data_raw'
LIST_DEFAULT = 'data/field_test_1200.csv'
OUT_DEFAULT = 'results/eval_app_parity_1200.csv'
OLD_DEFAULT = 'results/eval_terpadu_1200.csv'

COLUMNS = ['image_id', 'kaggle_label', 'prediction', 'confidence', 'lesion_ratio',
           'severity_score', 'leaf_area_ratio', 'qg_passed',
           'fusion_override_applied', 'src_cv_sha256', 'src_clf_sha256',
           'model_sha256', 'git_head', 'git_dirty', 'pipeline_sha']


def repo_path(path):
    """--list/--out/--old default to repo-relative; absolute Colab paths win."""
    return path if os.path.isabs(path) else os.path.join(REPO, path)


def show(path):
    path = os.path.abspath(path)
    return os.path.relpath(path, REPO) if path.startswith(REPO) else path


def pct(ok, n):
    return f'{ok}/{n} = {100.0 * ok / n:.2f}%' if n else '0/0 = n/a'


def index_images(data_root):
    """One walk -> basename map. ep.walk_images matches .jpg/.JPG/.jpeg/.png."""
    files = ep.walk_images(data_root)
    by_name, dupes = {}, set()
    for path in files:
        base = os.path.basename(path)
        if base in by_name:
            dupes.add(base)
            continue
        by_name[base] = path
        by_name.setdefault(base.lower(), path)  # Colab is case-sensitive
    return by_name, files, len(dupes)


def join_key(image_id):
    """Frozen list and old CSV both key on the basename of image_id."""
    return os.path.basename((image_id or '').replace('\\', '/')).strip()


def lookup(by_name, candidate):
    base = os.path.basename((candidate or '').replace('\\', '/')).strip()
    if not base:
        return None
    return by_name.get(base) or by_name.get(base.lower())


def resolve(by_name, row):
    """file_path basename first (the frozen list carries a Colab path), then image_id."""
    return (lookup(by_name, row['file_path'])
            or lookup(by_name, row['image_id']))


def to_short(raw):
    """kaggle value, app short name or app long name -> eval short name ('' if unknown)."""
    key = raw.strip()
    if key in KAGGLE_TO_CLASS:
        return KAGGLE_TO_CLASS[key]
    if key.lower() in KAGGLE_TO_CLASS:
        return KAGGLE_TO_CLASS[key.lower()]
    return key if key in SHORT_OF.values() else SHORT_OF.get(key, '')


def read_list(path):
    """Rows in list order; ground truth from visikom_class, then label, then kaggle_label."""
    rows, used, unmapped = [], {}, set()
    with open(path, newline='', encoding='utf-8-sig') as fh:
        for r in csv.DictReader(fh):
            gold = ''
            for col in ('visikom_class', 'label', 'kaggle_label'):
                raw = (r.get(col) or '').strip()
                if not raw:
                    continue
                short = to_short(raw)
                if short:
                    gold = short
                    used[col] = used.get(col, 0) + 1
                    break
                unmapped.add(f'{col}={raw!r}')
            rows.append({
                'image_id': (r.get('image_id') or '').strip(),
                'file_path': (r.get('file_path') or '').strip(),
                'label': (r.get('kaggle_label') or r.get('label') or '').strip(),
                'gold': gold,
            })
    return rows, used, unmapped


def read_old(path):
    """image_id (basename) -> row of the previous ROI+letterbox eval."""
    if not os.path.isfile(path):
        return {}
    rows = {}
    with open(path, newline='', encoding='utf-8-sig') as fh:
        for r in csv.DictReader(fh):
            key = join_key(r.get('image_id'))
            if key:
                rows[key] = r
    return rows


def main(argv):
    ap = argparse.ArgumentParser(add_help=True, description=__doc__.splitlines()[0])
    ap.add_argument('--data-root', default=DATA_ROOT_DEFAULT,
                    help='folder akar citra mentah (dicari per basename)')
    ap.add_argument('--list', default=LIST_DEFAULT, help='CSV daftar beku 1.200 citra')
    ap.add_argument('--out', default=OUT_DEFAULT, help='CSV keluaran')
    ap.add_argument('--old', default=OLD_DEFAULT, help='CSV eval lama untuk dibandingkan')
    ap.add_argument('--limit', type=int, default=0, help='hanya N baris pertama (0 = semua)')
    ap.add_argument('--progress', type=int, default=50,
                    help='cetak progres tiap N citra (0 = senyap)')
    args = ap.parse_args(argv)

    data_root = repo_path(args.data_root)
    if not os.path.isdir(data_root):
        print(f'! --data-root tidak ditemukan: {data_root}', file=sys.stderr)
        return 2
    list_path = repo_path(args.list)
    if not os.path.isfile(list_path):
        print(f'! --list tidak ditemukan: {list_path}', file=sys.stderr)
        return 2
    if not os.path.isfile(ep.MODEL_PATH):
        print(f'! model tidak ada: {ep.MODEL_PATH}', file=sys.stderr)
        return 2
    out_path = repo_path(args.out)
    old_path = repo_path(args.old)

    rows, gold_used, unmapped = read_list(list_path)
    if args.limit > 0:
        rows = rows[:args.limit]
    by_name, files, dupes = index_images(data_root)
    old_rows = read_old(old_path)

    print(f'Daftar   : {show(list_path)} ({len(rows)} baris)')
    dup_note = f', duplikat basename: {dupes}' if dupes else ''
    print(f'Data root: {data_root} ({len(files)} berkas citra terindeks{dup_note})')
    print(f'Eval lama: {show(old_path)} ({len(old_rows)} baris)')
    print('Ground truth (seluruh berkas): '
          + (', '.join(f'{col}={n}' for col, n in gold_used.items())
             if gold_used else 'tidak ada kolom terpakai'))
    for msg in sorted(unmapped):
        print(f'  ! nilai ground truth tak dikenal (sekali saja): {msg}')

    started = time.time()
    interp = ep.Interpreter(model_path=ep.MODEL_PATH)
    interp.allocate_tensors()
    in_idx = interp.get_input_details()[0]['index']
    out_idx = interp.get_output_details()[0]['index']

    prov = {
        'src_cv_sha256': ep.file_sha256(ep.SRC_CV)[:16],
        'src_clf_sha256': ep.file_sha256(ep.SRC_CLF)[:16],
        'model_sha256': ep.file_sha256(ep.MODEL_PATH),
        'pipeline_sha': ep.PIPELINE_SHA,
    }
    head, dirty = ep.git_state()
    prov['git_head'], prov['git_dirty'] = head, dirty

    records, evaluated = [], []  # evaluated: (image_id, gold, short prediction)
    unresolved, failed = [], []
    total = len(rows)

    for i, row in enumerate(rows, 1):
        image_id = row['image_id']
        path = resolve(by_name, row)
        if path is None:
            unresolved.append(image_id or '(image_id kosong)')
            continue
        try:
            rgb = ep.load_rgb(path)
            cvr = ep.cv_process(rgb)
            if cvr['is_leaf']:
                idx, conf, _second, fused = ep.classify(
                    interp, in_idx, out_idx, rgb, cvr['severity'], cvr['lesion_ratio'])
                prediction, conf_s = ep.CLASS_NAMES[idx], f'{conf:.6f}'
            else:
                prediction, conf_s, fused = ep.REJECT_LABEL, '', False
        except Exception as exc:
            # One bad file must not kill a 1.200-image run; it is reported, not hidden.
            failed.append(f'{image_id}: {type(exc).__name__}: {exc}')
            continue

        records.append({
            'image_id': image_id,
            'kaggle_label': row['label'] or row['gold'],
            'prediction': prediction,
            'confidence': conf_s,
            'lesion_ratio': f"{cvr['lesion_ratio']:.6f}",
            'severity_score': cvr['severity'],
            'leaf_area_ratio': f"{cvr['leaf_area_ratio']:.6f}",
            'qg_passed': cvr['quality_passed'],
            'fusion_override_applied': fused,
            **prov,
        })
        evaluated.append((join_key(image_id), row['gold'],
                          SHORT_OF.get(prediction, prediction)))
        if args.progress > 0 and (i % args.progress == 0 or i == total):
            print(f'  [{i}/{total}] {os.path.basename(path)} -> '
                  f'{SHORT_OF.get(prediction, prediction)}')

    os.makedirs(os.path.dirname(out_path) or '.', exist_ok=True)
    with open(out_path, 'w', newline='', encoding='utf-8') as fh:
        writer = csv.DictWriter(fh, fieldnames=COLUMNS)
        writer.writeheader()
        writer.writerows(records)

    elapsed = time.time() - started
    print()
    print(f'Resolved : {len(records)}/{total}   tidak ditemukan: {len(unresolved)}   '
          f'gagal proses: {len(failed)}')
    for name in unresolved[:20]:
        print(f'  ! tidak ditemukan: {name}')
    if len(unresolved) > 20:
        print(f'  ! ... {len(unresolved) - 20} berkas lain tidak ditemukan')
    for msg in failed[:20]:
        print(f'  ! gagal: {msg}')
    if len(failed) > 20:
        print(f'  ! ... {len(failed) - 20} kegagalan lain')
    print(f'CSV      : {show(out_path)} ({len(records)} baris)')
    print(f'src_cv: {prov["src_cv_sha256"]}  src_clf: {prov["src_clf_sha256"]}')
    print(f'model_sha256: {prov["model_sha256"]}')
    print(f'git: {head} dirty={dirty}  pipeline_sha: {prov["pipeline_sha"]}')

    sev = [0] * 5
    for r in records:
        sev[int(r['severity_score'])] += 1
    print('Distribusi severity: ' + ', '.join(f'{i}={c}' for i, c in enumerate(sev)))
    preds = {}
    for r in records:
        preds[r['prediction']] = preds.get(r['prediction'], 0) + 1
    print('Distribusi prediksi: ' + ', '.join(f'{k}={v}' for k, v in sorted(preds.items())))
    print(f'Fusion override: {sum(1 for r in records if r["fusion_override_applied"] is True)}')

    app_n = app_ok = rejected = 0
    for _image_id, gold, short in evaluated:
        if not gold:
            continue
        app_n += 1
        if short == ep.REJECT_LABEL:
            rejected += 1
        elif short == gold:
            app_ok += 1

    print()
    print(f'AKURASI app-path (label-level, ditolak={rejected} dihitung salah): '
          f'{pct(app_ok, app_n)}')
    if old_rows:
        old_n = old_ok = agree_n = agree = 0
        pairs = {}
        for image_id, gold, short in evaluated:
            old = old_rows.get(image_id)
            if old is None:
                continue
            # Same vocabulary normalisation on the old side: a long-name or
            # kaggle-value column must not silently score 0%.
            old_pred = to_short(old.get('predicted_class') or '')
            old_gold = to_short(old.get('visikom_class') or '')
            if old_gold:
                old_n += 1
                old_ok += old_pred == old_gold
            if old_pred:
                agree_n += 1
                if old_pred == short:
                    agree += 1
                else:
                    key = f'{old_pred} -> {short}'
                    pairs[key] = pairs.get(key, 0) + 1
        print(f'AKURASI eval lama (ROI+letterbox): {pct(old_ok, old_n)}')
        if app_n and old_n:
            delta = 100.0 * (app_ok / app_n - old_ok / old_n)
            print(f'Selisih app-path - lama: {delta:+.2f} poin persentase')
        print(f'Kesesuaian label app vs lama: {pct(agree, agree_n)}')
        if pairs:
            print('Top 10 pasangan tidak sepakat (lama -> baru):')
            for key, count in sorted(pairs.items(), key=lambda kv: (-kv[1], kv[0]))[:10]:
                print(f'  {key} ({count})')
        else:
            print('Tidak ada pasangan tidak sepakat pada subset yang sama.')
    else:
        print(f'! {show(old_path)} tidak ada: perbandingan dengan eval lama dilewati.')

    print(f'Waktu: {elapsed:.1f} detik '
          f'({elapsed / max(1, len(records)):.2f} detik/citra)')
    return 0 if records else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
