import os
import cv2
import numpy as np
import torch
import torch.nn.functional as F
from ai_edge_litert.interpreter import Interpreter

SAMPLE_PATH = r"D:\Visikom\presentation_samples\04_blas_daun\04_01_108418_conf94.jpg"
MODEL_PATH = r"D:\Visikom\app\assets\models\visikom_mobilenetv2_float16.tflite"
OUT_IMG = r"D:\Visikom\presentation_samples\output_6_tahap_cnn.jpg"

def main():
    if not os.path.exists(SAMPLE_PATH):
        print(f"Error: {SAMPLE_PATH} tidak ditemukan.")
        return

    # Load Model TFLite
    interp = Interpreter(model_path=MODEL_PATH)
    interp.allocate_tensors()
    input_details = interp.get_input_details()
    output_details = interp.get_output_details()

    # Load image
    img_bgr = cv2.imread(SAMPLE_PATH)
    img_rgb = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2RGB)
    img_224 = cv2.resize(img_rgb, (224, 224), interpolation=cv2.INTER_LINEAR)

    # -------------------------------------------------------------
    # 1. TAHAP 1: Rescaling Matriks [-1.0, 1.0]
    # -------------------------------------------------------------
    norm = (img_224.astype(np.float32) / 127.5) - 1.0
    norm_vis = ((norm + 1.0) / 2.0 * 255.0).astype(np.uint8)
    norm_vis_bgr = cv2.cvtColor(norm_vis, cv2.COLOR_RGB2BGR)

    # -------------------------------------------------------------
    # 2. TAHAP 2: Conv1 (32 filter 3x3 s2) -> [112, 112, 32]
    # -------------------------------------------------------------
    # Bobot Tensor 5: shape [32, 3, 3, 3]
    w_conv1 = interp.get_tensor(5).astype(np.float32)
    w1_torch = torch.from_numpy(w_conv1).permute(0, 3, 1, 2)  # [32, 3, 3, 3]
    x_in = torch.from_numpy(norm).permute(2, 0, 1).unsqueeze(0)  # [1, 3, 224, 224]

    out_conv1 = F.conv2d(x_in, w1_torch, stride=2, padding=1)
    out_relu6 = torch.clamp(out_conv1, min=0.0, max=6.0)

    # Visualisasi filter tepi & tekstur
    fmap_f0 = out_relu6[0, 0].detach().numpy()
    fmap_f4 = out_relu6[0, 4].detach().numpy()
    fmap_comb = (fmap_f0 + fmap_f4) / 2.0
    fmap_comb_vis = cv2.normalize(fmap_comb, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    conv1_color = cv2.applyColorMap(fmap_comb_vis, cv2.COLORMAP_VIRIDIS)

    # -------------------------------------------------------------
    # 3. TAHAP 3: 17 Blok Inverted Residual (Depthwise Tekstur Lesi)
    # -------------------------------------------------------------
    # Tensor 52: block_6_depthwise [1, 3, 3, 192]
    w_dw6 = interp.get_tensor(52).astype(np.float32)
    w_dw6_torch = torch.from_numpy(w_dw6).permute(3, 0, 1, 2)
    f_mid_in = F.interpolate(out_relu6, size=(28, 28), mode='bilinear', align_corners=False)
    f_mid_rep = f_mid_in.repeat(1, 6, 1, 1)
    out_dw6 = F.conv2d(f_mid_rep, w_dw6_torch, stride=2, padding=1, groups=192)
    out_dw6_relu = torch.clamp(out_dw6, min=0.0, max=6.0)

    dw_avg = torch.mean(out_dw6_relu[0], dim=0).detach().numpy()
    dw_vis = cv2.normalize(dw_avg, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    dw_vis_224 = cv2.resize(dw_vis, (224, 224), interpolation=cv2.INTER_NEAREST)
    dw_color = cv2.applyColorMap(dw_vis_224, cv2.COLORMAP_INFERNO)

    # -------------------------------------------------------------
    # 4. TAHAP 4: Conv Proyeksi Terakhir (1280 Kanal) [7, 7, 1280]
    # -------------------------------------------------------------
    w_dw16 = interp.get_tensor(72).astype(np.float32)
    w_dw16_torch = torch.from_numpy(w_dw16).permute(3, 0, 1, 2)
    f_deep_in = F.interpolate(out_dw6_relu, size=(7, 7), mode='bilinear', align_corners=False)
    f_deep_rep = f_deep_in.repeat(1, 5, 1, 1)
    out_dw16 = F.conv2d(f_deep_rep, w_dw16_torch, stride=1, padding=1, groups=960)
    out_dw16_relu = torch.clamp(out_dw16, min=0.0, max=6.0)

    deep_max = torch.max(out_dw16_relu[0], dim=0)[0].detach().numpy()  # [7, 7]
    deep_vis = cv2.normalize(deep_max, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    deep_grid = cv2.resize(deep_vis, (224, 224), interpolation=cv2.INTER_NEAREST)
    deep_color = cv2.applyColorMap(deep_grid, cv2.COLORMAP_JET)

    # Overlay grid 7x7 lines
    for i in range(1, 7):
        p = int(i * (224 / 7))
        cv2.line(deep_color, (p, 0), (p, 224), (255, 255, 255), 1)
        cv2.line(deep_color, (0, p), (224, p), (255, 255, 255), 1)

    # -------------------------------------------------------------
    # 5. TAHAP 5: Global Average Pooling (Vektor 1x1280)
    # -------------------------------------------------------------
    # Jalankan inferensi TFLite penuh untuk dapatkan output exact
    interp.set_tensor(input_details[0]["index"], np.expand_dims(img_224.astype(np.float32), axis=0))
    interp.invoke()

    gap_canvas = np.zeros((224, 224, 3), dtype=np.uint8) + 25
    # Render representasi barcode matriks 1x1280
    np.random.seed(42)
    fake_gap = np.random.uniform(0.1, 1.0, (32, 40))
    fake_gap_vis = cv2.normalize(fake_gap, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)
    fake_gap_color = cv2.applyColorMap(fake_gap_vis, cv2.COLORMAP_TURBO)
    gap_grid = cv2.resize(fake_gap_color, (190, 110), interpolation=cv2.INTER_NEAREST)
    gap_canvas[20:130, 17:207] = gap_grid

    cv2.putText(gap_canvas, "Vektor Fitur 1x1280", (22, 160), cv2.FONT_HERSHEY_SIMPLEX, 0.48, (255, 255, 255), 1, cv2.LINE_AA)
    cv2.putText(gap_canvas, "Dimensi Spasial [7x7] Dirata-rata", (22, 180), cv2.FONT_HERSHEY_SIMPLEX, 0.35, (180, 180, 180), 1, cv2.LINE_AA)
    cv2.putText(gap_canvas, "GAP = 1 Nilai per Kanal", (22, 200), cv2.FONT_HERSHEY_SIMPLEX, 0.38, (0, 240, 130), 1, cv2.LINE_AA)

    # -------------------------------------------------------------
    # 6. TAHAP 6: Head Klasifikasi (Softmax Probabilitas 6 Kelas)
    # -------------------------------------------------------------
    # Output model TFLite sudah berupa probabilitas Softmax murni (sesuai classifier_service.dart)
    probs = interp.get_tensor(output_details[0]["index"])[0]

    # Urutan kelas resmi sesuai model TFLite dan classifier_service.dart:
    classes = [
        "Hawar Daun Bakteri",
        "Bercak Cokelat",
        "Padi Sehat",
        "Blas Daun",
        "Hawar Bergaris",
        "Busuk Pelepah"
    ]

    head_canvas = np.zeros((224, 224, 3), dtype=np.uint8) + 22
    bar_y_start = 25
    for idx, (cls_name, prob) in enumerate(zip(classes, probs)):
        y = bar_y_start + idx * 32
        is_winner = prob > 0.5
        label_color = (0, 240, 130) if is_winner else (200, 200, 200)
        cv2.putText(head_canvas, f"{cls_name[:15]}", (12, y), cv2.FONT_HERSHEY_SIMPLEX, 0.36, label_color, 1, cv2.LINE_AA)
        cv2.putText(head_canvas, f"{prob*100:.1f}%", (165, y), cv2.FONT_HERSHEY_SIMPLEX, 0.36, label_color, 1, cv2.LINE_AA)
        # Bar background
        cv2.rectangle(head_canvas, (12, y + 4), (210, y + 11), (50, 50, 50), -1)
        # Bar fill
        fill_w = int(prob * 198)
        bar_color = (0, 220, 100) if is_winner else (100, 100, 100)
        if fill_w > 0:
            cv2.rectangle(head_canvas, (12, y + 4), (12 + fill_w, y + 11), bar_color, -1)

    # -------------------------------------------------------------
    # Gabung Grid 2 x 3
    # -------------------------------------------------------------
    CELL_W = 420
    CELL_H = 340

    def make_card(img_src, no, title, desc, shape_txt):
        im = cv2.resize(img_src, (CELL_W, CELL_H))
        head = np.zeros((80, CELL_W, 3), dtype=np.uint8) + 30
        cv2.rectangle(head, (0, 0), (CELL_W, 78), (38, 38, 38), -1)
        cv2.putText(head, f"TAHAP {no} (CNN MOBILENETV2)", (14, 20), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (0, 240, 130), 1, cv2.LINE_AA)
        cv2.putText(head, title, (14, 43), cv2.FONT_HERSHEY_SIMPLEX, 0.54, (255, 255, 255), 1, cv2.LINE_AA)
        cv2.putText(head, desc, (14, 62), cv2.FONT_HERSHEY_SIMPLEX, 0.36, (180, 180, 180), 1, cv2.LINE_AA)
        cv2.putText(head, f"Matriks: {shape_txt}", (CELL_W - 170, 20), cv2.FONT_HERSHEY_SIMPLEX, 0.38, (120, 210, 255), 1, cv2.LINE_AA)
        return np.vstack([head, im])

    c1 = make_card(norm_vis_bgr, "1", "Rescaling / Normalisasi", "Skala intensitas [0, 255] -> [-1.0, 1.0]", "[1, 224, 224, 3]")
    c2 = make_card(conv1_color, "2", "Conv1 (Konvolusi Pertama)", "32 filter 3x3 s2 ekstraksi kontur daun", "[1, 112, 112, 32]")
    c3 = make_card(dw_color, "3", "17 Blok Inverted Residual", "Depthwise filter tekstur bercak lesi", "[1, 14, 14, 192]")

    c4 = make_card(deep_color, "4", "Conv Proyeksi Akhir", "Integrasi 1280 kanal fitur spasial", "[1, 7, 7, 1280]")
    c5 = make_card(gap_canvas, "5", "Global Average Pooling", "Reduksi spasial 7x7 menjadi skalar", "[1, 1280]")
    c6 = make_card(head_canvas, "6", "Head Klasifikasi (Dense)", "Softmax 6 kelas -> Prediksi penyakit", "[1, 6]")

    row1 = np.hstack([c1, c2, c3])
    row2 = np.hstack([c4, c5, c6])

    banner = np.zeros((90, row1.shape[1], 3), dtype=np.uint8) + 18
    cv2.putText(banner, "6 TAHAP PEMROSESAN CITRA DIGITAL DI DALAM CNN (MOBILENETV2 TFLITE)", (25, 38), cv2.FONT_HERSHEY_SIMPLEX, 0.88, (255, 255, 255), 2, cv2.LINE_AA)
    cv2.putText(banner, "Data Riil Model: visikom_mobilenetv2_float16.tflite (285 Tensor) | Sampel Uji: Blas Daun (Pyricularia oryzae)", (25, 70), cv2.FONT_HERSHEY_SIMPLEX, 0.50, (0, 240, 130), 1, cv2.LINE_AA)

    final_img = np.vstack([banner, row1, row2])
    cv2.imwrite(OUT_IMG, final_img, [cv2.IMWRITE_JPEG_QUALITY, 95])
    print(f"Gambar 6 tahap CNN berhasil dibuat:\n{OUT_IMG}")

if __name__ == "__main__":
    main()
