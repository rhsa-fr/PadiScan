"""Eval the SHIPPED PadiScan path (CV gate + MobileNetV2 float16) in Python.

Mirrors, parameter for parameter:
  app/lib/services/cv_pipeline_service.dart   (CV branch: downscale, Laplacian,
      brightness, ExG, Otsu, closing r=6, leaf gate, CIELab a* lesions,
      severity bands, QC thresholds)
  app/lib/services/classifier_tflite.dart     (224x224 stretch resize, RGB,
      float32 0-255 tensor, softmax passthrough, Healthy->disease fusion)
  image 4.12.0 copyResize(Interpolation.linear) on uint8 pixels:
      fx = x * (srcW / w), ix = trunc(fx), kx = fx - ix, nx = min(ix+1, srcW-1),
      out = icc + kx*(inc - icc + ky*(icc + inn - icn - inc)) + ky*(icn - icc),
      truncating to int (see image/lib/src/transform/_resize_bytes.dart).
Interpreter plumbing matches tools/test_external_benchmark.py (ai_edge_litert).

No TensorFlow, no network, no new dependencies.

Usage:
  python tools/eval_app_parity.py presentation_samples --labels presentation_samples/daftar_sampel_presentasi_terbaru.csv
  python tools/eval_app_parity.py test_external_images
  python tools/eval_app_parity.py --selftest
"""
import argparse
import csv
import hashlib
import json
import os
import subprocess
import sys

import cv2
import numpy as np
from PIL import Image
from ai_edge_litert.interpreter import Interpreter

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODEL_PATH = os.path.join(REPO, 'app', 'assets', 'models', 'visikom_mobilenetv2_float16.tflite')
SRC_CV = os.path.join(REPO, 'app', 'lib', 'services', 'cv_pipeline_service.dart')
SRC_CLF = os.path.join(REPO, 'app', 'lib', 'services', 'classifier_tflite.dart')
OUT_CSV = os.path.join(REPO, 'results', 'eval_parity_local.csv')
IMAGE_EXT = ('.jpg', '.jpeg', '.png')

# ---- constant block (hashed into pipeline_sha) ------------------------------
MAX_DIM = 640
BLUR_MIN = 60.0
BRIGHT_MIN = 40.0
BRIGHT_MAX = 225.0
EXG_EPS = 1e-5
MORPH_RADIUS = 6
LEAF_AREA_MIN = 0.06
VEG_GREEN_RATIO_MIN = 0.06
VEG_GREEN_EXG_MIN = 0.05
VEG_LEAF_AREA_MIN = 0.05
VEG_MEAN_EXG_MIN = 0.0
LESION_ASTAR_MIN = 4.0
LESION_EXG_MAX = 0.05
SEV_BANDS = (0.30, 0.15, 0.05, 0.001)
INPUT_SIZE = 224
FUSION_HEALTHY_IDX = 2
FUSION_SEV_MIN = 2
FUSION_LESION_MIN = 0.05
FUSION_DISEASE_PROB_MIN = 0.15
CLASS_NAMES = [
    'Hawar Daun Bakteri (Kresek)',  # 0
    'Bercak Cokelat Daun',          # 1
    'Padi Sehat (Bebas Penyakit)',  # 2
    'Blas Daun (Penyakit Blas)',    # 3
    'Hawar Daun Bergaris (Scald)',  # 4
    'Busuk Pelepah Daun',           # 5
]
REJECT_LABEL = 'Ditolak (Non-Leaf Gate)'

PIPELINE_SHA = hashlib.sha256(json.dumps({
    'max_dim': MAX_DIM, 'blur_min': BLUR_MIN, 'bright_min': BRIGHT_MIN,
    'bright_max': BRIGHT_MAX, 'exg_eps': EXG_EPS, 'morph_radius': MORPH_RADIUS,
    'leaf_area_min': LEAF_AREA_MIN, 'veg_green_ratio_min': VEG_GREEN_RATIO_MIN,
    'veg_green_exg_min': VEG_GREEN_EXG_MIN, 'veg_leaf_area_min': VEG_LEAF_AREA_MIN,
    'veg_mean_exg_min': VEG_MEAN_EXG_MIN, 'lesion_astar_min': LESION_ASTAR_MIN,
    'lesion_exg_max': LESION_EXG_MAX, 'sev_bands': SEV_BANDS,
    'input_size': INPUT_SIZE, 'fusion': [FUSION_HEALTHY_IDX, FUSION_SEV_MIN,
                                         FUSION_LESION_MIN, FUSION_DISEASE_PROB_MIN],
    'classes': CLASS_NAMES,
}, sort_keys=True).encode('utf-8')).hexdigest()[:12]


# ---- pipeline pieces --------------------------------------------------------
def load_rgb(path):
    """3-channel RGB, as image 4.12.0 decodes (grayscale JPEG replicates Y).

    image 4.12.0 bakes EXIF orientation during JPEG decode; PIL does not, so a
    rotated file is refused instead of silently feeding a rotated frame.
    """
    with Image.open(path) as im:
        orientation = im.getexif().get(0x0112, 1)
        if orientation != 1:
            raise ValueError(f'{path}: EXIF orientation {orientation} unsupported')
        return np.asarray(im.convert('RGB'), dtype=np.uint8)


def dart_resize_linear(rgb, width, height):
    sh, sw = rgb.shape[:2]
    if width == sw and height == sh:
        return rgb.copy()
    xs = np.arange(width, dtype=np.float64) * (sw / width)
    ys = np.arange(height, dtype=np.float64) * (sh / height)
    ix = xs.astype(np.int64)
    iy = ys.astype(np.int64)
    kx = (xs - ix)[None, :, None]
    ky = (ys - iy)[:, None, None]
    nx = np.minimum(ix + 1, sw - 1)
    ny = np.minimum(iy + 1, sh - 1)
    icc = rgb[np.ix_(iy, ix)].astype(np.float64)
    inc = rgb[np.ix_(iy, nx)].astype(np.float64)
    icn = rgb[np.ix_(ny, ix)].astype(np.float64)
    inn = rgb[np.ix_(ny, nx)].astype(np.float64)
    out = icc + kx * (inc - icc + ky * (icc + inn - icn - inc)) + ky * (icn - icc)
    return np.clip(np.floor(out), 0, 255).astype(np.uint8)


def luminance(rgb):
    f = rgb.astype(np.float64)
    return (0.299 * (f[..., 0] / 255.0) + 0.587 * (f[..., 1] / 255.0)
            + 0.114 * (f[..., 2] / 255.0)) * 255.0


def laplacian_variance(lum):
    if lum.shape[0] < 3 or lum.shape[1] < 3:
        return 0.0
    lap = (lum[:-2, 1:-1] + lum[2:, 1:-1] + lum[1:-1, :-2] + lum[1:-1, 2:]
           - 4.0 * lum[1:-1, 1:-1])
    mean = float(lap.mean())
    return max(0.0, float((lap * lap).mean()) - mean * mean)


def exg_map(rgb):
    f = rgb.astype(np.float64)
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    return (2.0 * g - r - b) / (r + g + b + EXG_EPS)


def otsu_threshold(vals8):
    """Same loop as _calculateOtsuThreshold (256 bins, ties keep first max)."""
    hist = np.bincount(vals8.ravel(), minlength=256).astype(np.int64)
    total = vals8.size
    sum_all = float(np.dot(np.arange(256), hist))
    sum_b = 0.0
    w_b = 0
    max_var = 0.0
    threshold = 128
    for t in range(256):
        w_b += int(hist[t])
        if w_b == 0:
            continue
        w_f = total - w_b
        if w_f == 0:
            break
        sum_b += t * int(hist[t])
        m_b = sum_b / w_b
        m_f = (sum_all - sum_b) / w_f
        var_between = float(w_b) * float(w_f) * (m_b - m_f) * (m_b - m_f)
        if var_between > max_var:
            max_var = var_between
            threshold = t
    return threshold


def morphological_close(mask, radius):
    """Separable dilate->erode with clamped windows == rect kernel + replicate."""
    k = np.ones((2 * radius + 1, 2 * radius + 1), np.uint8)
    src = mask.astype(np.uint8)
    dil = cv2.dilate(src, k, borderType=cv2.BORDER_REPLICATE)
    ero = cv2.erode(dil, k, borderType=cv2.BORDER_REPLICATE)
    return ero.astype(bool)


def cie_lab_a(rgb):
    f = rgb.astype(np.float64) / 255.0
    lin = np.where(f > 0.04045, np.power((f + 0.055) / 1.055, 2.4), f / 12.92)
    rl, gl, bl = lin[..., 0], lin[..., 1], lin[..., 2]
    x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) * 100.0
    y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) * 100.0
    fx = x / 95.047
    fy = y / 100.0
    fx = np.where(fx > 0.008856, np.power(fx, 1.0 / 3.0), 7.787 * fx + 16.0 / 116.0)
    fy = np.where(fy > 0.008856, np.power(fy, 1.0 / 3.0), 7.787 * fy + 16.0 / 116.0)
    return 500.0 * (fx - fy)


def severity_from_ratio(ratio):
    if ratio > SEV_BANDS[0]:
        return 4
    if ratio > SEV_BANDS[1]:
        return 3
    if ratio > SEV_BANDS[2]:
        return 2
    if ratio > SEV_BANDS[3]:
        return 1
    return 0


def cv_process(rgb):
    h, w = rgb.shape[:2]
    if max(h, w) > MAX_DIM:
        if w > h:
            work = dart_resize_linear(rgb, MAX_DIM, int(np.floor(0.5 + MAX_DIM * (h / w))))
        else:
            work = dart_resize_linear(rgb, int(np.floor(0.5 + MAX_DIM * (w / h))), MAX_DIM)
    else:
        work = rgb

    total = work.shape[0] * work.shape[1]
    lum = luminance(work)
    blur = laplacian_variance(lum)
    brightness = float(lum.mean())

    rejects = []
    if blur < BLUR_MIN:
        rejects.append('blur')
    if brightness < BRIGHT_MIN:
        rejects.append('dark')
    elif brightness > BRIGHT_MAX:
        rejects.append('bright')

    exg = exg_map(work)
    lo, hi = float(exg.min()), float(exg.max())
    rng = (hi - lo) if (hi - lo) > 0 else 1.0
    exg8 = np.clip(np.floor((exg - lo) / rng * 255.0 + 0.5), 0, 255).astype(np.uint8)

    leaf = morphological_close(exg8 >= otsu_threshold(exg8), MORPH_RADIUS)
    leaf_pixels = int(leaf.sum())
    leaf_area_ratio = leaf_pixels / total
    if leaf_area_ratio < LEAF_AREA_MIN:
        rejects.append('leaf_area')

    green_ratio = float((exg > VEG_GREEN_EXG_MIN).sum()) / total
    mean_exg = float(exg.mean())
    is_leaf = bool(green_ratio >= VEG_GREEN_RATIO_MIN and mean_exg > VEG_MEAN_EXG_MIN
                   and leaf_area_ratio >= VEG_LEAF_AREA_MIN)
    if not is_leaf:
        rejects.append('not_leaf')

    a_star = cie_lab_a(work)
    lesion = leaf & ((a_star > LESION_ASTAR_MIN) | (exg < LESION_EXG_MAX))
    lesion_ratio = (int(lesion.sum()) / leaf_pixels) if leaf_pixels > 0 else 0.0

    return {
        'blur': blur,
        'brightness': brightness,
        'leaf_area_ratio': leaf_area_ratio,
        'is_leaf': is_leaf,
        'quality_passed': not rejects,
        'lesion_ratio': lesion_ratio,
        'severity': severity_from_ratio(lesion_ratio),
    }


def apply_fusion(probs, severity, lesion_ratio):
    """classifier_tflite.dart decision fusion. Returns (index, overridden)."""
    idx = int(np.argmax(probs))
    if idx == FUSION_HEALTHY_IDX and severity >= FUSION_SEV_MIN and lesion_ratio >= FUSION_LESION_MIN:
        cand = probs.copy()
        cand[FUSION_HEALTHY_IDX] = -1.0
        best = int(np.argmax(cand))
        if probs[best] >= FUSION_DISEASE_PROB_MIN:
            return best, True
    return idx, False


def classify(interpreter, input_index, output_index, rgb, severity, lesion_ratio):
    inp = dart_resize_linear(rgb, INPUT_SIZE, INPUT_SIZE).astype(np.float32)[None, ...]
    interpreter.set_tensor(input_index, inp)
    interpreter.invoke()
    probs = interpreter.get_tensor(output_index)[0].astype(np.float64)
    idx, fused = apply_fusion(probs, severity, lesion_ratio)
    second = int(np.argmax(np.where(np.arange(len(probs)) == idx, -1.0, probs)))
    return idx, float(probs[idx]), second, fused


# ---- io --------------------------------------------------------------------
def walk_images(folder):
    out = []
    for root, _dirs, names in os.walk(folder):
        for n in sorted(names):
            if n.lower().endswith(IMAGE_EXT):
                out.append(os.path.join(root, n))
    return sorted(out)


def label_rows(folder, labels_csv):
    """Rows follow the labels CSV; files resolved via 'Jalur Berkas' or basename."""
    by_name = {}
    for p in walk_images(folder):
        by_name.setdefault(os.path.basename(p), p)
    rows = []
    with open(labels_csv, newline='', encoding='utf-8-sig') as fh:
        for row in csv.DictReader(fh):
            name = (row.get('Nama Berkas') or '').strip()
            if not name:
                continue
            cand = os.path.join(folder, (row.get('Jalur Berkas') or '').strip())
            path = cand if os.path.isfile(cand) else by_name.get(name)
            if path is None:
                print(f'  ! lewati (berkas tidak ada): {name}')
                continue
            rows.append((path, (row.get('Ground Truth') or '').strip(),
                         (row.get('Prediksi PadiScan') or '').strip()))
    return rows


def git_state():
    """HEAD plus a dirty marker, once per run; 'unknown' without git.

    HEAD alone does not identify the mirrored code here: the working tree
    carries uncommitted edits and classifier_tflite.dart is untracked.
    """
    try:
        head = subprocess.run(['git', 'rev-parse', '--short', 'HEAD'], cwd=REPO,
                              capture_output=True, text=True, check=True).stdout.strip()
        status = subprocess.run(['git', 'status', '--porcelain'], cwd=REPO,
                                capture_output=True, text=True, check=True).stdout
        return head, ('true' if status.strip() else 'false')
    except Exception:
        return 'unknown', 'unknown'


def file_sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def is_correct(ground_truth, prediction, is_leaf):
    if ground_truth.startswith('Bukan Daun'):
        return not is_leaf
    return ground_truth == prediction


def main(argv):
    ap = argparse.ArgumentParser(add_help=True, description=__doc__.splitlines()[0])
    ap.add_argument('paths', nargs='*', help='folder atau daftar berkas citra')
    ap.add_argument('--labels', help='CSV ground truth (kolom Nama Berkas / Ground Truth)')
    ap.add_argument('--selftest', action='store_true', help='jalankan self-check assert')
    args = ap.parse_args(argv)

    if args.selftest:
        return run_selftest()
    if not args.paths:
        ap.error('butuh folder citra atau daftar berkas')

    if args.labels:
        folder = args.paths[0] if os.path.isdir(args.paths[0]) else \
            (os.path.dirname(args.paths[0]) or '.')
        # The CSV defines the sample set; images in the folder but not in the
        # CSV are not evaluated.
        rows = label_rows(folder, args.labels)
    else:
        files = []
        for p in args.paths:
            files.extend(walk_images(p) if os.path.isdir(p) else [p])
        rows = [(p, '', '') for p in files]
    if not rows:
        print('Tidak ada citra untuk dievaluasi.')
        return 1

    interpreter = Interpreter(model_path=MODEL_PATH)
    interpreter.allocate_tensors()
    in_idx = interpreter.get_input_details()[0]['index']
    out_idx = interpreter.get_output_details()[0]['index']
    m_sha = file_sha256(MODEL_PATH)
    cv_sha = file_sha256(SRC_CV)[:16]
    clf_sha = file_sha256(SRC_CLF)[:16]
    head, dirty = git_state()

    records = []
    for path, gt, csv_pred in rows:
        rgb = load_rgb(path)
        cvr = cv_process(rgb)
        if cvr['is_leaf']:
            idx, conf, second, fused = classify(interpreter, in_idx, out_idx, rgb,
                                                cvr['severity'], cvr['lesion_ratio'])
            prediction, conf_s = CLASS_NAMES[idx], f'{conf:.6f}'
            second_s = CLASS_NAMES[second]
        else:
            prediction, conf_s, second_s, fused = REJECT_LABEL, '', '', False
        records.append({
            'image_path': os.path.relpath(path, REPO).replace(os.sep, '/'),
            'src_cv_sha256': cv_sha,
            'src_clf_sha256': clf_sha,
            'model_sha256': m_sha,
            'git_head': head,
            'git_dirty': dirty,
            'pipeline_sha': PIPELINE_SHA,
            'prediction': prediction,
            'confidence': conf_s,
            'second_choice': second_s,
            'lesion_ratio': f"{cvr['lesion_ratio']:.6f}",
            'severity_score': cvr['severity'],
            'leaf_area_ratio': f"{cvr['leaf_area_ratio']:.6f}",
            'qg_passed': cvr['quality_passed'],
            'fusion_override_applied': fused,
            'ground_truth': gt,
            'is_correct': is_correct(gt, prediction, cvr['is_leaf']) if gt else '',
        })

    cols = ['image_path', 'src_cv_sha256', 'src_clf_sha256', 'model_sha256',
            'git_head', 'git_dirty', 'pipeline_sha', 'prediction', 'confidence',
            'second_choice', 'lesion_ratio', 'severity_score', 'leaf_area_ratio',
            'qg_passed', 'fusion_override_applied', 'ground_truth', 'is_correct']
    os.makedirs(os.path.dirname(OUT_CSV), exist_ok=True)
    with open(OUT_CSV, 'w', newline='', encoding='utf-8') as fh:
        writer = csv.DictWriter(fh, fieldnames=cols)
        writer.writeheader()
        writer.writerows(records)

    print(f'Baris: {len(records)}  -> {os.path.relpath(OUT_CSV, REPO)}')
    print(f'src_cv: {cv_sha}  src_clf: {clf_sha}')
    print(f'model_sha256: {m_sha}  git: {head} dirty={dirty}  pipeline_sha: {PIPELINE_SHA}')
    sev = [0, 0, 0, 0, 0]
    for r in records:
        sev[int(r['severity_score'])] += 1
    print('Distribusi severity: ' + ', '.join(f'{i}={c}' for i, c in enumerate(sev)))
    preds = {}
    for r in records:
        preds[r['prediction']] = preds.get(r['prediction'], 0) + 1
    print('Distribusi prediksi: ' + ', '.join(f'{k}={v}' for k, v in sorted(preds.items())))
    print(f'Fusion override: {sum(1 for r in records if r["fusion_override_applied"] is True)}')

    labelled = [r for r in records if r['ground_truth']]
    if labelled:
        ok = sum(1 for r in labelled if r['is_correct'] is True)
        print(f'Akurasi (gt CSV): {ok}/{len(labelled)} = {100.0 * ok / len(labelled):.2f}%')
        old = [(r, p) for r, p in zip(labelled, [x[2] for x in rows if x[1]]) if p]
        if old:
            same = sum(1 for r, p in old
                       if (r['prediction'] == p) or
                       (r['prediction'].startswith('Ditolak') and p.startswith('Ditolak')))
            print(f'Kesesuaian vs kolom Prediksi PadiScan: {same}/{len(old)} = '
                  f'{100.0 * same / len(old):.2f}%')
    return 0


# ---- self-check ------------------------------------------------------------
def run_selftest():
    assert CLASS_NAMES == ['Hawar Daun Bakteri (Kresek)', 'Bercak Cokelat Daun',
                           'Padi Sehat (Bebas Penyakit)', 'Blas Daun (Penyakit Blas)',
                           'Hawar Daun Bergaris (Scald)', 'Busuk Pelepah Daun']
    assert [severity_from_ratio(v) for v in (0.3001, 0.30, 0.1501, 0.15, 0.0501,
                                             0.05, 0.0011, 0.001, 0.0)] == \
           [4, 3, 3, 2, 2, 1, 1, 0, 0]

    row = np.array([[[0, 0, 0], [255, 255, 255]]], dtype=np.uint8).repeat(2, axis=0)
    assert np.array_equal(dart_resize_linear(row, 2, 2), row)
    up = dart_resize_linear(row, 4, 4)
    assert up.shape == (4, 4, 3) and up[0, :, 0].tolist() == [0, 127, 255, 255], up[0, :, 0]

    # Vectorised bilinear must equal a literal transcription of the Dart loop.
    rng = np.random.default_rng(7)
    small = rng.integers(0, 256, size=(5, 7, 3), dtype=np.uint8)
    got = dart_resize_linear(small, 3, 4)
    for y in range(4):
        fy = y * (5 / 4)
        iy, ky = int(fy), fy - int(fy)
        ny = min(iy + 1, 4)
        for x in range(3):
            fx = x * (7 / 3)
            ix, kx = int(fx), fx - int(fx)
            nx = min(ix + 1, 6)
            for c in range(3):
                icc, inc = float(small[iy, ix, c]), float(small[iy, nx, c])
                icn, inn = float(small[ny, ix, c]), float(small[ny, nx, c])
                want = icc + kx * (inc - icc + ky * (icc + inn - icn - inc)) + ky * (icn - icc)
                assert got[y, x, c] == int(want), (y, x, c, got[y, x, c], want)

    # Two classes of 100 px; the loop keeps the first t attaining max variance.
    vals = np.array(list(range(10, 30)) * 5 + list(range(200, 220)) * 5, dtype=np.uint8)
    t = otsu_threshold(vals)
    assert t == 29 and int((vals >= t).sum()) == 105, t

    mask = np.zeros((41, 41), dtype=bool)
    mask[15:26, 15:26] = True
    mask[20, 20] = False
    closed = morphological_close(mask, MORPH_RADIUS)
    # Closing fills the 1px hole and, being dilate->erode, does not grow the block.
    assert closed[20, 20] and closed[15, 15] and closed[25, 25]
    assert not closed[14, 14] and not closed[0, 0] and not closed[35, 35]

    assert abs(float(cie_lab_a(np.array([[[128, 128, 128]]], dtype=np.uint8))[0, 0])) < 0.5
    assert float(cie_lab_a(np.array([[[0, 255, 0]]], dtype=np.uint8))[0, 0]) < -50.0
    assert float(exg_map(np.array([[[0, 255, 0]]], dtype=np.uint8))[0, 0]) > 1.9

    # Healthy wins but a disease class holds >= 15%: override to the best disease.
    probs = np.array([0.25, 0.05, 0.45, 0.10, 0.10, 0.05])
    assert apply_fusion(probs, 2, 0.06) == (0, True)
    assert apply_fusion(probs, 1, 0.06) == (2, False)   # severity too low
    assert apply_fusion(probs, 3, 0.01) == (2, False)   # lesion ratio too low
    # Healthy wins and no disease class reaches 15%: keep Healthy.
    weak = np.array([0.10, 0.14, 0.53, 0.10, 0.10, 0.03])
    assert apply_fusion(weak, 2, 0.06) == (2, False)

    assert is_correct('Bukan Daun (Meja Kayu)', REJECT_LABEL, False) is True
    assert is_correct('Bukan Daun (Meja Kayu)', CLASS_NAMES[2], True) is False
    assert is_correct(CLASS_NAMES[3], CLASS_NAMES[3], True) is True
    assert is_correct(CLASS_NAMES[3], CLASS_NAMES[1], True) is False
    print('selftest: OK')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
