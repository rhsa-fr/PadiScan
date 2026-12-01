import os
import cv2
import numpy as np
from pathlib import Path

SAMPLE_PATH = r"D:\Visikom\presentation_samples\04_blas_daun\04_01_108418_conf94.jpg"
OUT_IMG = r"D:\Visikom\presentation_samples\output_pipeline_sel3.jpg"

def white_balance_gray_world(img_bgr: np.ndarray) -> np.ndarray:
    b, g, r = cv2.split(img_bgr.astype(np.float32))
    mean_b, mean_g, mean_r = np.mean(b), np.mean(g), np.mean(r)
    mean_gray = (mean_b + mean_g + mean_r) / 3.0
    if mean_b == 0 or mean_g == 0 or mean_r == 0:
        return img_bgr.copy()
    b = np.clip(b * (mean_gray / mean_b), 0, 255)
    g = np.clip(g * (mean_gray / mean_g), 0, 255)
    r = np.clip(r * (mean_gray / mean_r), 0, 255)
    return cv2.merge([b, g, r]).astype(np.uint8)

def excess_green_exg(img_bgr: np.ndarray) -> np.ndarray:
    img_f = img_bgr.astype(np.float32)
    b, g, r = img_f[:, :, 0], img_f[:, :, 1], img_f[:, :, 2]
    total = r + g + b + 1e-6
    rn, gn, bn = r / total, g / total, b / total
    exg = 2.0 * gn - rn - bn
    exg_uint8 = np.clip((exg + 1.0) * 127.5, 0, 255).astype(np.uint8)
    return exg_uint8

def segment_leaf_otsu_morph(img_bgr: np.ndarray, exg_uint8: np.ndarray) -> np.ndarray:
    _, mask_raw = cv2.threshold(exg_uint8, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    k_open = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    mask_open = cv2.morphologyEx(mask_raw, cv2.MORPH_OPEN, k_open, iterations=2)
    k_close = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))
    mask_clean = cv2.morphologyEx(mask_open, cv2.MORPH_CLOSE, k_close, iterations=3)
    return mask_clean

def extract_leaf_roi(img_bgr: np.ndarray, leaf_mask: np.ndarray, margin: float = 0.08) -> tuple:
    h_img, w_img = img_bgr.shape[:2]
    contours, _ = cv2.findContours(leaf_mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return img_bgr.copy(), leaf_mask.copy(), (0, 0, w_img, h_img), False

    largest_cnt = max(contours, key=cv2.contourArea)
    x, y, w, h = cv2.boundingRect(largest_cnt)
    dx = int(w * margin)
    dy = int(h * margin)
    x0 = max(0, x - dx)
    y0 = max(0, y - dy)
    x1 = min(w_img, x + w + dx)
    y1 = min(h_img, y + h + dy)

    if (x1 - x0) < 24 or (y1 - y0) < 24:
        return img_bgr.copy(), leaf_mask.copy(), (0, 0, w_img, h_img), False

    roi_img = img_bgr[y0:y1, x0:x1]
    roi_mask = leaf_mask[y0:y1, x0:x1]
    return roi_img, roi_mask, (x0, y0, x1 - x0, y1 - y0), True

def detect_lesion_lab(
    img_bgr: np.ndarray,
    leaf_mask: np.ndarray,
    a_thresh: int = 132,
    min_area_ratio: float = 0.002,
    min_solidity: float = 0.3
) -> np.ndarray:
    lab = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2LAB)
    a_star = lab[:, :, 1]
    lesion_candidate = ((a_star > a_thresh) & (leaf_mask > 0)).astype(np.uint8) * 255
    leaf_pixels = np.count_nonzero(leaf_mask)
    if leaf_pixels == 0:
        return np.zeros_like(leaf_mask)

    min_blob_area = int(min_area_ratio * leaf_pixels)
    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(lesion_candidate)

    lesion_clean = np.zeros_like(leaf_mask)
    for i in range(1, num_labels):
        area = stats[i, cv2.CC_STAT_AREA]
        if area < min_blob_area:
            continue
        comp_mask = (labels == i).astype(np.uint8)
        cnts, _ = cv2.findContours(comp_mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        if not cnts:
            continue
        hull = cv2.convexHull(cnts[0])
        hull_area = cv2.contourArea(hull)
        solidity = area / (hull_area + 1e-6)
        if solidity >= min_solidity:
            lesion_clean[labels == i] = 255

    return lesion_clean

def compute_severity(leaf_mask: np.ndarray, lesion_mask: np.ndarray) -> tuple:
    leaf_px = np.count_nonzero(leaf_mask)
    lesion_px = np.count_nonzero(lesion_mask)
    if leaf_px == 0:
        return 0.0, 0
    ratio = lesion_px / float(leaf_px)
    if ratio == 0.0: score = 0
    elif ratio < 0.05: score = 1
    elif ratio < 0.15: score = 2
    elif ratio < 0.30: score = 3
    else: score = 4
    return ratio, score

def letterbox_image(img_bgr: np.ndarray, target_size: tuple = (224, 224)) -> np.ndarray:
    h, w = img_bgr.shape[:2]
    th, tw = target_size
    scale = min(tw / w, th / h)
    nw = max(1, int(round(w * scale)))
    nh = max(1, int(round(h * scale)))
    interp = cv2.INTER_AREA if scale < 1.0 else cv2.INTER_LINEAR
    resized = cv2.resize(img_bgr, (nw, nh), interpolation=interp)
    canvas = np.zeros((th, tw, 3), dtype=np.uint8)
    top = (th - nh) // 2
    left = (tw - nw) // 2
    canvas[top:top+nh, left:left+nw] = resized
    return canvas

def main():
    img = cv2.imread(SAMPLE_PATH)
    img_wb = white_balance_gray_world(img)
    exg = excess_green_exg(img_wb)
    leaf_mask = segment_leaf_otsu_morph(img_wb, exg)
    roi_img, roi_mask, bbox, roi_valid = extract_leaf_roi(img_wb, leaf_mask)
    lesion_mask = detect_lesion_lab(img_wb, leaf_mask)
    lesion_ratio, severity_score = compute_severity(leaf_mask, lesion_mask)
    letterbox_224 = letterbox_image(roi_img, (224, 224))

    # Lesion overlay
    overlay = img_wb.copy()
    overlay[lesion_mask > 0] = [0, 0, 255]
    lesion_vis = cv2.addWeighted(img_wb, 0.5, overlay, 0.5, 0)

    # Bounding box drawn on leaf mask
    bx, by, bw, bh = bbox
    bbox_vis = cv2.cvtColor(leaf_mask, cv2.COLOR_GRAY2BGR)
    cv2.rectangle(bbox_vis, (bx, by), (bx + bw, by + bh), (0, 255, 0), 3)

    CELL_W = 380
    CELL_H = 380

    def make_tile(m, t1, t2, tag):
        im = cv2.resize(m, (CELL_W, CELL_H))
        h = np.zeros((75, CELL_W, 3), dtype=np.uint8) + 32
        cv2.rectangle(h, (0, 0), (CELL_W, 73), (40, 40, 40), -1)
        cv2.putText(h, tag, (12, 20), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (0, 240, 130), 1, cv2.LINE_AA)
        cv2.putText(h, t1, (12, 43), cv2.FONT_HERSHEY_SIMPLEX, 0.52, (255, 255, 255), 1, cv2.LINE_AA)
        cv2.putText(h, t2, (12, 63), cv2.FONT_HERSHEY_SIMPLEX, 0.36, (180, 180, 180), 1, cv2.LINE_AA)
        return np.vstack([h, im])

    p1 = make_tile(img, "1. Citra Asli (RGB)", "Format input awal dari kamera", "[INPUT MENTAH]")
    p2 = make_tile(img_wb, "2. Gray-World White Balance", "Koreksi pencahayaan terik matahari", "[RESTORASI]")
    p3 = make_tile(cv2.cvtColor(exg, cv2.COLOR_GRAY2BGR), "3. Excess Green (ExG)", "2G - R - B memisahkan klorofil", "[INDEKS VEGETASI]")
    p4 = make_tile(bbox_vis, "4. Otsu + Morfologi + BBox", "Mask daun + Bounding Box ROI (+8%)", "[SEGMENTASI & ROI]")

    p5 = make_tile(roi_img, "5. Crop ROI Daun", "Fokus area daun utama", "[CROP]")
    p6 = make_tile(lesion_vis, "6. Deteksi Lesi CIELab a*", f"Peta nekrosis (Rasio: {lesion_ratio*100:.1f}%)", "[EKSTRAKSI LESI]")
    p7 = make_tile(letterbox_224, "7. Letterbox 224x224", "Padding simetris menjaga aspek rasio", "[NORMALISASI GEOMETRI]")

    # Panel 8: Komparasi CNN
    cnn_input_direct = cv2.resize(img, (224, 224))
    p8 = make_tile(cnn_input_direct, "8. Citra Yang Diterima CNN", "Full-frame RGB 224x224 tanpa padding", "[INPUT CNN FINAL]")

    r1 = np.hstack([p1, p2, p3, p4])
    r2 = np.hstack([p5, p6, p7, p8])

    banner = np.zeros((85, r1.shape[1], 3), dtype=np.uint8) + 20
    cv2.putText(banner, "HASIL OUTPUT TIAP FUNGSI KODE PIPELINE (SEL 3 NOTEBOOK)", (25, 36), cv2.FONT_HERSHEY_SIMPLEX, 0.82, (255, 255, 255), 2, cv2.LINE_AA)
    cv2.putText(banner, f"Skor Keparahan: Tingkat {severity_score} | Rasio Lesi: {lesion_ratio*100:.2f}% | Perhatikan perbedaan Panel 7 (Letterbox) vs Panel 8 (Input CNN)", (25, 66), cv2.FONT_HERSHEY_SIMPLEX, 0.48, (0, 240, 130), 1, cv2.LINE_AA)

    full = np.vstack([banner, r1, r2])
    cv2.imwrite(OUT_IMG, full, [cv2.IMWRITE_JPEG_QUALITY, 95])
    print(f"Hasil disimpan: {OUT_IMG}")

if __name__ == "__main__":
    main()
