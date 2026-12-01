import os
import cv2
import numpy as np
from ai_edge_litert.interpreter import Interpreter

SAMPLE_PATH = r"D:\Visikom\presentation_samples\04_blas_daun\04_01_108418_conf94.jpg"
MODEL_PATH = r"D:\Visikom\app\assets\models\visikom_mobilenetv2_float16.tflite"
OUT_IMG = r"D:\Visikom\presentation_samples\perbandingan_pemrosesan_citra.jpg"

def main():
    if not os.path.exists(SAMPLE_PATH):
        print(f"File {SAMPLE_PATH} tidak ditemukan.")
        return

    img_bgr = cv2.imread(SAMPLE_PATH)
    h_orig, w_orig = img_bgr.shape[:2]

    # ==========================================
    # 1. Classical CV Pipeline Stages
    # ==========================================
    # Scale work image
    max_dim = max(h_orig, w_orig)
    scale = 640.0 / max_dim if max_dim > 640 else 1.0
    img_work = cv2.resize(img_bgr, (int(w_orig * scale), int(h_orig * scale)))

    # ExG
    b, g, r = cv2.split(img_work.astype(np.float64))
    total = r + g + b + 1e-5
    exg = (2.0 * g - r - b) / total
    min_exg, max_exg = float(np.min(exg)), float(np.max(exg))
    exg_range = (max_exg - min_exg) if (max_exg - min_exg) > 0 else 1.0
    exg_8u = np.clip((exg - min_exg) / exg_range * 255.0, 0, 255).astype(np.uint8)

    # Otsu + Morphological Closing
    _, otsu_mask = cv2.threshold(exg_8u, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    kernel_close = cv2.getStructuringElement(cv2.MORPH_RECT, (13, 13))
    leaf_mask = cv2.morphologyEx(otsu_mask, cv2.MORPH_CLOSE, kernel_close)

    # CIELab a* Lesion Extraction
    lab = cv2.cvtColor(img_work, cv2.COLOR_BGR2LAB)
    a_ch = lab[:, :, 1].astype(np.float32) - 128.0
    b_ch = lab[:, :, 2].astype(np.float32) - 128.0
    lesion_cond = (leaf_mask > 0) & ((a_ch > 4.0) | (exg < 0.05))

    # Lesion Overlay
    lesion_overlay = img_work.copy()
    lesion_overlay[lesion_cond] = [0, 0, 255]  # Red overlay on lesions
    lesion_vis = cv2.addWeighted(img_work, 0.45, lesion_overlay, 0.55, 0)

    # ==========================================
    # 2. CNN TFLite Internal Feature Maps
    # ==========================================
    interpreter = Interpreter(model_path=MODEL_PATH)
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()

    img_rgb = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2RGB)
    img_224 = cv2.resize(img_rgb, (224, 224))
    inp_tensor = np.expand_dims(img_224.astype(np.float32), axis=0)

    interpreter.set_tensor(input_details[0]["index"], inp_tensor)
    interpreter.invoke()

    # Tensor 220: Conv1 ReLU6 [1, 112, 112, 32] -> Early Low-level Edges & Texture
    fmap_early = interpreter.get_tensor(220)[0]  # [112, 112, 32]
    early_vis = np.mean(fmap_early, axis=-1)
    early_vis = cv2.normalize(early_vis, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    early_vis_color = cv2.applyColorMap(early_vis, cv2.COLORMAP_VIRIDIS)

    # Tensor 245: block_7_depthwise_relu_1 [1, 14, 14, 384] -> Mid-level Lesion Textures
    fmap_mid = interpreter.get_tensor(245)[0]  # [14, 14, 384]
    mid_vis = np.max(fmap_mid, axis=-1)
    mid_vis = cv2.normalize(mid_vis, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    mid_vis_resized = cv2.resize(mid_vis, (224, 224), interpolation=cv2.INTER_CUBIC)
    mid_vis_color = cv2.applyColorMap(mid_vis_resized, cv2.COLORMAP_INFERNO)

    # Tensor 281: out_relu_1 [1, 7, 7, 1280] -> High-level Semantic Class Attention (CAM)
    fmap_high = interpreter.get_tensor(281)[0]  # [7, 7, 1280]
    high_vis = np.mean(fmap_high, axis=-1)
    high_vis = cv2.normalize(high_vis, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    high_vis_resized = cv2.resize(high_vis, (w_orig, h_orig), interpolation=cv2.INTER_CUBIC)
    heatmap_color = cv2.applyColorMap(high_vis_resized, cv2.COLORMAP_JET)

    # Overlay Heatmap on Original
    cnn_attention_overlay = cv2.addWeighted(img_bgr, 0.5, heatmap_color, 0.5, 0)

    # ==========================================
    # 3. Create Uniform Comparative Grid (2 x 4)
    # ==========================================
    CELL_W = 360
    CELL_H = 360

    def prepare_cell(img_cell, title, desc, tag):
        c = cv2.resize(img_cell, (CELL_W, CELL_H))
        # Top header bar
        header = np.zeros((70, CELL_W, 3), dtype=np.uint8) + 24
        cv2.rectangle(header, (0, 0), (CELL_W, 68), (35, 35, 35), -1)
        # Tag badge
        cv2.putText(header, tag, (12, 22), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (0, 220, 100), 1, cv2.LINE_AA)
        cv2.putText(header, title, (12, 45), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 1, cv2.LINE_AA)
        cv2.putText(header, desc, (12, 62), cv2.FONT_HERSHEY_SIMPLEX, 0.38, (180, 180, 180), 1, cv2.LINE_AA)
        return np.vstack([header, c])

    p1 = prepare_cell(img_bgr, "1. Citra Asli Kamera (RGB)", "Format input awal tanpa filter", "[INPUT AWAL]")
    p2 = prepare_cell(cv2.cvtColor(exg_8u, cv2.COLOR_GRAY2BGR), "2. Indeks Klorofil (ExG)", "2G - R - B: klorofil terang, tanah padam", "[CV KLASIK - TAHAP 1]")
    p3 = prepare_cell(cv2.cvtColor(leaf_mask, cv2.COLOR_GRAY2BGR), "3. Mask Daun (Otsu + Closing)", "Biner adaptif + tutup lubang (r=6)", "[CV KLASIK - TAHAP 2]")
    p4 = prepare_cell(lesion_vis, "4. Peta Lesi CIELab a*", "Segmentasi lesi nekrosis merah (a* > 4)", "[CV KLASIK - OUTPUT]")

    p5 = prepare_cell(cv2.cvtColor(img_224, cv2.COLOR_RGB2BGR), "5. Tensor Input CNN 224x224", "Resize bilinear + rescale [-1, 1]", "[CNN - PRA-PROSES]")
    p6 = prepare_cell(early_vis_color, "6. Feature Map Lapisan Awal (Conv1)", "Filter 3x3 s2: ekstraksi tepi & kontur", "[CNN - FITUR RENDAH]")
    p7 = prepare_cell(mid_vis_color, "7. Depthwise Conv (Blok 7)", "Penyaringan spasial tekstur lesi blas", "[CNN - FITUR MENENGAH]")
    p8 = prepare_cell(cnn_attention_overlay, "8. Atensi Semantik Akhir (CAM)", "Fokus neural network pada lesi aktif", "[CNN - OUTPUT ATENSI]")

    row1 = np.hstack([p1, p2, p3, p4])
    row2 = np.hstack([p5, p6, p7, p8])

    # Super Banner
    banner = np.zeros((80, row1.shape[1], 3), dtype=np.uint8) + 18
    cv2.putText(banner, "PADISCAN: PERBANDINGAN KOMPARATIF PEMROSESAN CITRA (CV KLASIK vs LAPISAN CNN)", (25, 34), cv2.FONT_HERSHEY_SIMPLEX, 0.75, (255, 255, 255), 2, cv2.LINE_AA)
    cv2.putText(banner, "Sampel Uji: Blas Daun (Pyricularia oryzae) | Model: MobileNetV2 float16 | Uji Beku Unseen Test Set 1.200", (25, 62), cv2.FONT_HERSHEY_SIMPLEX, 0.48, (0, 230, 120), 1, cv2.LINE_AA)

    final_grid = np.vstack([banner, row1, row2])

    cv2.imwrite(OUT_IMG, final_grid, [cv2.IMWRITE_JPEG_QUALITY, 94])
    print(f"Perbandingan visual pemrosesan citra berhasil disimpan ke:\n{OUT_IMG}")

if __name__ == "__main__":
    main()
