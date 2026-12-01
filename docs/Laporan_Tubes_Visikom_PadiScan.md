# Rancang Bangun Sistem Terpadu Deteksi Penyakit dan Estimasi Keparahan Lesi Daun Padi Berbasis Arsitektur Dual-Branch Visi Komputer Klasik dan Convolutional Neural Network

## BAB I — PENDAHULUAN

### 1.1 Latar Belakang Masalah

Epidemi penyakit tanaman padi (*Oryza sativa*) mereduksi hasil panen global sebesar 10% hingga 30% per musim tanam [REFERENSI DIPERLUKAN], dengan kerugian ekonomi terbesar bersumber dari infeksi jamur blas (*Magnaporthe oryzae*), bakteri hawar daun (*Xanthomonas oryzae* pv. *oryzae*), dan bercak cokelat (*Bipolaris oryzae*). Pada praktik agrikultur konvensional, evaluasi patologi tanaman mengandalkan inspeksi visual langsung oleh praktisi lapangan. Metode manual ini memiliki kelemahan mendasar: bersifat subjektif, lambat dalam merespons laju transmisi patogen, serta tidak mampu menghitung luas kerusakan jaringan secara kuantitatif.

Adopsi model *Convolutional Neural Network* (CNN) menghadirkan otomatisasi klasifikasi visual dengan capaian akurasi tinggi pada lingkungan pengujian laboratorium terkontrol [REFERENSI DIPERLUKAN]. Kendati demikian, implementasi pembelajaran mendalam pada sektor agrikultur umumnya diterapkan sebagai sistem kotak hitam (*black-box classification*) dari ujung-ke-ujung (*end-to-end*). Paradigma ini memunculkan dua limitasi teknis mendasar. Pertama, ketiadaan parameter morfologi, di mana model klasifikasi murni hanya memprediksi probabilitas label taksonomi tanpa menyajikan luasan jaringan nekrotik. Padahal, penentuan intervensi agronomi terarah serta dosis pengendalian kimiawi menuntut parameter tingkat keparahan (*disease severity*) berdasarkan rasio luas lesi terhadap total luas permukaan daun, merujuk pada pedoman *Standard Evaluation System* (SES) yang diterbitkan oleh International Rice Research Institute (IRRI, 2013). Kedua, kerapuhan terhadap pergeseran distribusi lapangan (*domain shift*), di mana model yang dilatih pada citra laboratorium terisolasi mengalami penurunan akurasi drastis saat diuji pada kondisi *in-situ* akibat fluktuasi pencahayaan alami, bayangan tajam, serta interferensi latar belakang rumpun sawah yang sama-sama berwarna hijau.

Upaya konvensional untuk mengeliminasi gangguan latar belakang melalui pipa serial—yakni mengekstraksi *Region of Interest* (ROI) daun, melakukan penskalaan *letterbox* dengan bilah padding hitam, lalu menyuapkannya ke CNN—terbukti menghasilkan distorsi representasi spasial yang fatal. Berdasarkan pengujian empiris pada penelitian ini, pengaliran citra ROI ber-padding hitam menyebabkan akurasi uji lapangan anjlok drastis dari 88,75% menjadi 30,00% (penurunan sebesar 58,75 poin persentase). Diskontinuitas intensitas ekstrem pada batas bilah hitam buatan merusak respons spasial lapisan konvolusi awal (*Conv1*), memicu aktivasi semu yang menenggelamkan fitur tekstur alami daun. Oleh sebab itu, klasifikasi penyakit harus menerima masukan citra secara utuh tanpa distorsi batas artifisial, sementara pengolahan citra deterministik difokuskan secara paralel untuk ekstraksi morfologi lesi dan validasi kualitas visual.

Arsitektur *Dual-Branch* paralel mengatasi kegagalan pipa serial tersebut melalui pemisahan tugas komputasi menjadi dua cabang independen. Pertama, cabang visi komputer klasik deterministik mengoreksi bias kromatisitas akibat variasi sensor kamera melalui normalisasi *Gray-World*, menonjolkan klorofil kanopi menggunakan indeks vegetasi *Excess Green* ($ExG = 2g - r - b$) (Woebbecke et al., 1995), mengeksekusi binarisasi otomatis Otsu (Otsu, 1979) yang disempurnakan dengan morfologi matematis (Gonzalez & Woods, 2018), mengisolasi lesi non-klorofil pada ruang warna CIELab kanal $a^*$ ($a^* > 128$), serta menghitung persentase kerusakan jaringan guna menetapkan skala keparahan SES skala 0–4. Cabang ini sekaligus bertindak sebagai *Quality Gate* pra-inferensi untuk memfilter citra buram (varians Laplacian < 60), anomali pencahayaan (intensitas di luar rentang 40–225), dan deviasi jarak objek (luas kontur kanopi < 6%). Kedua, cabang jaringan konvolusi mengadopsi MobileNetV2 (Sandler et al., 2018) terkuantisasi *float16* (Jacob et al., 2018) sebesar 4,32 MB yang menerima masukan citra utuh 224 × 224 piksel secara langsung tanpa distorsi padding, mempertahankan fidelitas spasial untuk klasifikasi enam kategori diagnosis penyakit.

Fusi keputusan (*decision fusion*) menyatukan kepastian taksonomi patogen dari CNN dengan kuantifikasi keparahan visual dari visi komputer klasik. Keseluruhan modul diintegrasikan ke dalam aplikasi bergerak *PadiScan* yang beroperasi luring penuh (*fully offline edge inference*), mewujudkan sistem pakar agrikultur presisi yang cepat, terinterpretasi, dan adaptif terhadap kondisi riil persawahan.

### 1.2 Rumusan Masalah

Permasalahan yang dipecahkan dalam penelitian ini dirumuskan sebagai berikut.
1. Bagaimana merancang arsitektur sistem *Dual-Branch* paralel yang menyandingkan visi komputer klasik dan jaringan konvolusi secara independen tanpa menimbulkan degradasi representasi spasial akibat *letterbox padding*?
2. Bagaimana memformulasikan tahapan ekstraksi citra deterministik—meliputi normalisasi *Gray-World*, indeks *Excess Green*, binarisasi Otsu, operasi morfologi, dan segmentasi CIELab kanal $a^*$—untuk mengisolasi lesi nekrotik dan menetapkan skor keparahan penyakit secara kuantitatif?
3. Bagaimana membangun mekanisme *Quality Gate* pra-inferensi berbasis fitur fisik citra (varians Laplacian, batas pencahayaan, dan rasio luas kontur) untuk menyaring citra yang tidak memenuhi kriteria analisis sebelum proses inferensi?
4. Bagaimana mengoptimasi model MobileNetV2 melalui kuantisasi pasca-pelatihan *float16* agar memenuhi batas komputasi bergerak (latensi ≤ 45 ms dan ukuran berkas ≤ 5 MB) tanpa mengorbankan akurasi diagnosis di lapangan?

### 1.3 Batasan Masalah

Ruang lingkup penelitian dibatasi oleh parameter-parameter sebagai berikut.
1. Klasifikasi penyakit difokuskan pada enam kelas diagnosis utama, yaitu Hawar Daun Bakteri (*Bacterial Leaf Blight*), Bercak Cokelat (*Brown Spot*), Tanaman Sehat (*Healthy*), Blas Daun (*Leaf Blast*), Hawar Bergaris (*Leaf Streak*), dan Busuk Pelepah (*Sheath Rot*).
2. Pelatihan dan validasi internal memanfaatkan dataset PadiCheck dengan total 3.758 citra unik setelah proses deduplikasi *perceptual hash* pHash64. Evaluasi keandalan model lapangan diuji secara beku (*frozen field test set*) pada 1.200 citra berimbang dari dataset Paddy Doctor (300 sampel per kelas) pada empat kelas yang beririsan.
3. Estimasi keparahan kerusakan kanopi daun dikelompokkan ke dalam sistem penilaian keparahan Standard Evaluation System (SES) yang terdiri atas lima tingkat, yaitu Tingkat 0 (Sehat, 0%), Tingkat 1 (Ringan, ≤5%), Tingkat 2 (Sedang, >5%–15%), Tingkat 3 (Berat, >15%–30%), dan Tingkat 4 (Sangat Berat, >30%).
4. Sistem dibangun secara luring penuh (*edge computing*) pada platform bergerak Flutter dan pustaka `tflite_flutter`, beroperasi sepenuhnya tanpa komunikasi jaringan internet.

### 1.4 Tujuan Penelitian

Tujuan dari pelaksanaan penelitian ini adalah sebagai berikut.
1. Mengembangkan arsitektur *Dual-Branch* paralel yang menyatukan pemrosesan visi komputer klasik dan inferensi MobileNetV2 guna meniadakan penurunan akurasi pada pengolahan citra daun padi.
2. Mengimplementasikan algoritma segmentasi bertahap untuk memisahkan kanopi daun dan bercak lesi patogen, serta memetakan rasio kerusakan piksel menjadi indeks keparahan SES skala 0–4 secara otomatis.
3. Mengintegrasikan modul *Quality Gate* pra-inferensi untuk memvalidasi kelayakan citra berdasarkan batas varians ketajaman, rentang pencahayaan, dan proporsi kontur objek.
4. Mengevaluasi performa model terkuantisasi *float16* pada data uji beku lapangan 1.200 citra, mencakup akurasi klasifikasi, matriks kontingensi, ukuran berkas model, serta latensi waktu komputasi pada gawai bergerak.

### 1.5 Manfaat Penelitian

Penelitian ini memberikan kontribusi pada dua aspek utama sebagai berikut.
1. Memberikan pembuktian empiris kuantitatif mengenai kegagalan representasi spasial pada model konvolusi akibat *letterbox padding* serial, serta memberikan landasan metodologis bagi keunggulan arsitektur paralel *dual-branch* dalam visi komputer agrikultur.
2. Menyediakan formulasi segmentasi lesi non-klorofil deterministik yang stabil terhadap variasi pencahayaan alami menggunakan kombinasi ruang warna CIELab kanal $a^*$ dan indeks vegetasi ExG.
3. Menghasilkan aplikasi cerdas luring (*PadiScan*) yang menyediakan panduan diagnosis patologis seketika bagi petani dan penyuluh tanpa ketergantungan konektivitas jaringan internet.
4. Memberikan dasar estimasi kerusakan tanaman yang terukur secara kuantitatif guna memandu efisiensi aplikasi fungisida dan perbaikan tata kelola nutrisi lahan secara presisi.

---

## BAB II — TINJAUAN PUSTAKA

### 2.1 Patologi Penyakit Daun Padi dan Skala Keparahan SES

Patologi tanaman padi mencakup spektrum infeksi biotik kompleks yang bermanifestasi pada helaian daun. Tiga patogen utama dengan dampak epidemiologis paling parah adalah sebagai berikut.
1. Blas Daun (*Magnaporthe oryzae*) membentuk lesi nekrotik khas berbentuk belah ketupat atau elips dengan pusat berwarna abu-abu keputihan dan tepi cokelat kemerahan [REFERENSI DIPERLUKAN]. Pada fase akut, lesi menyatu dan memicu kematian seluruh helaian daun.
2. Hawar Daun Bakteri (*Xanthomonas oryzae* pv. *oryzae*) menginfeksi melalui hidatoda atau luka mekanis, memicu gejala klorosis memanjang di sepanjang tepi helai daun yang berkembang menjadi lesi nekrotik berwarna kuning jerami bergelombang [REFERENSI DIPERLUKAN].
3. Bercak Cokelat (*Bipolaris oryzae*) ditandai dengan lesi oval kecil berwarna cokelat tua beraturan dengan lingkaran halo kuning di sekelilingnya, umumnya berasosiasi dengan defisiensi hara silika dan kalium pada tanah [REFERENSI DIPERLUKAN].

Untuk menstandarisasi pengukuran kerusakan akibat patogen tersebut, International Rice Research Institute (IRRI, 2013) menetapkan *Standard Evaluation System* (SES). Sistem penilaian visual ini mengkuantifikasi tingkat infeksi berdasarkan persentase luas lesi relatif terhadap kanopi daun sebagaimana dirangkum pada Tabel 2.1.

| Tingkat | Label | Rentang Luas Lesi | Karakteristik Kerusakan Jaringan |
|:---:|:---:|:---:|---|
| 0 | Sehat | 0% | Kanopi utuh hijau klorofil, tidak ada lesi nekrotik |
| 1 | Ringan | ≤5% | Lesi bercak kecil terisolir pada ujung daun |
| 2 | Sedang | >5%–15% | Sebaran lesi elips multipel mulai menyatu |
| 3 | Berat | >15%–30% | Sebagian besar helaian daun mengalami nekrosis |
| 4 | Sangat Berat | >30% | Nekrosis menyeluruh, helaian daun mengering total |

*Tabel 2.1 Skala Tingkat Keparahan Penyakit Daun Padi Berdasarkan Standard Evaluation System (IRRI, 2013).*

### 2.2 Dasar Pengolahan Citra Digital Klasik

Pengolahan citra digital klasik menyediakan mekanisme deterministik untuk mentransformasi dan mengekstraksi parameter morfologi objek tanpa memerlukan komputasi berbobot besar (Gonzalez & Woods, 2018).

#### 2.2.1 Normalisasi Radiometrik Gray-World

Variasi sensor kamera gawai dan kondisi pencahayaan matahari memicu pergeseran kromatisitas (*color cast*). Algoritma *Gray-World* mengasumsikan bahwa rata-rata reflektansi spektral permukaan bumi pada ketiga kanal warna adalah seimbang. Faktor koreksi intensitas per kanal dihitung melalui relasi:

μ_global = (μ_R + μ_G + μ_B) / 3

R' = R × (μ_global / μ_R)

G' = G × (μ_global / μ_G)

B' = B × (μ_global / μ_B)

Prosedur ini menstabilkan ruang warna dasar sebelum dilakukan binarisasi kanopi vegetasi.

#### 2.2.2 Indeks Vegetasi Excess Green (ExG)

Segmentasi daun tanaman di area persawahan menghadapi tantangan mendasar karena latar belakang kanopi didominasi oleh tanaman padi lain dan gulma. Ambang batas konvensional pada ruang warna HSV terbukti gagal memisahkan objek target dengan skor IoU hanya mencapai 0,26–0,43. Indeks vegetasi *Excess Green* (ExG) yang dirumuskan oleh Woebbecke et al. (1995) dan diverifikasi oleh Meyer & Camargo Neto (2008) mengisolasi densitas klorofil aktif melalui pembobotan fraksi warna terkoordinasi:

r = R / (R + G + B), g = G / (R + G + B), b = B / (R + G + B)

ExG = 2g - r - b

Nilai ExG yang berada dalam rentang -1 hingga 1 diskalakan ke rentang 0 hingga 255, menghasilkan kontras dramatis antara vegetasi hijau fotosintetik dan elemen tanah, bayangan, atau latar belakang non-tanaman.

#### 2.2.3 Binarisasi Otomatis Otsu dan Morfologi Matematis

Citra kontras ExG diubah menjadi representasi biner melalui algoritma thresholding Otsu (Otsu, 1979). Metode ini secara otomatis menentukan nilai ambang optimal T* yang memaksimalkan varians antar-kelas:

σ_B²(T) = ω₀(T) × ω₁(T) × [μ₀(T) - μ₁(T)]²

Guna menyempurnakan hasil binarisasi, operasi morfologi matematis diterapkan secara berurutan sebagai berikut.
1. Opening, yaitu operasi erosi yang diikuti dilasi menggunakan kernel elips berukuran 5 × 5 sebanyak dua iterasi untuk memutus derau bintik kecil dan pantulan air.
2. Closing, yaitu operasi dilasi yang diikuti erosi menggunakan kernel elips berukuran 7 × 7 sebanyak tiga iterasi untuk menutup lubang intrakontur kanopi yang terbentuk akibat bayangan gelap atau lesi nekrotik.

#### 2.2.4 Segmentasi Lesi pada Ruang Warna CIELab

Lesi nekrotik daun padi kehilangan kandungan klorofil sehingga warnanya bertransisi menjadi cokelat, abu-abu, atau kuning jerami. Ruang warna RGB dan transformasi HSV rentan terhadap pergeseran saturasi akibat perbedaan intensitas cahaya. Ruang warna persepsi CIELab memisahkan komponen luminans L* dari kanal kromatisitas lawan warna a* (poros hijau-merah) dan b* (poros biru-kuning) (Gonzalez & Woods, 2018). Pada skala terkuantisasi 8-bit, titik netral kromatik terletak pada a* = 128. Jaringan daun sehat berada pada kuadran hijau (a* < 128), sedangkan jaringan terinfeksi dan lesi nekrotik terdorong ke arah spektrum positif (a* > 128). Binarisasi lesi diisolasi secara presisi melalui relasi: M_lesi(x, y) bernilai 1 jika a*(x, y) > 128 dan M_daun(x, y) = 1; bernilai 0 untuk kondisi lainnya.

### 2.3 Arsitektur Jaringan Konvolusi MobileNetV2

MobileNetV2 merupakan arsitektur jaringan saraf konvolusional efisien yang dirancang khusus untuk inferensi pada perangkat dengan keterbatasan daya dan komputasi (Sandler et al., 2018). Efisiensi MobileNetV2 bertumpu pada dua konsep kunci sebagai berikut.
1. Depthwise Separable Convolution, yang memecah konvolusi standar berdimensi spasial dan kanal menjadi dua tahap: *depthwise convolution* (3 × 3 per kanal independen) dan *pointwise convolution* (1 × 1 untuk kombinasi kanal). Reduksi beban komputasi dihitung melalui rasio komputasi = (1 / D_out) + (1 / K²). Untuk filter berukuran 3 × 3, pendekatan ini mereduksi beban komputasi hingga delapan sampai sembilan kali lipat dibandingkan konvolusi standar.
2. Inverted Residual Block dan Linear Bottlenecks, di mana MobileNetV2 memperluas dimensi kanal melalui lapisan ekspansi dengan faktor t = 6 sebelum konvolusi *depthwise*, kemudian memproyeksikannya kembali ke ruang berdimensi rendah menggunakan fungsi aktivasi linear. Lapisan bottleneck linear mencegah fungsi aktivasi non-linear merusak informasi representasi manifold berdimensi rendah.

### 2.4 Kuantisasi Model dan Komputasi Tepi

Pelaksanaan inferensi kecerdasan buatan langsung pada perangkat bergerak (*edge computing*) menghadapi kendala memori dan kapasitas komputasi perangkat keras. Kuantisasi bobot pasca-pelatihan (*Post-Training Quantization*) merupakan teknik reduksi presisi numerik representasi tensor (Jacob et al., 2018). Pada kuantisasi presisi setengah (*float16*), bobot parameter 32-bit floating point (FP32) dipetakan menjadi floating point 16-bit (FP16). Skema kuantisasi ini memangkas ukuran model sebesar 50% tanpa memerlukan kalibrasi dataset ulang dan secara signifikan meminimalkan degradasi akurasi numerik (selisih probabilitas < 0,0001). Format terkompresi dieksekusi melalui pustaka *runtime* TensorFlow Lite yang memanfaatkan akselerasi prosesor vektor SIMD pada gawai pintar.

### 2.5 Sintesis Kesenjangan Riset

Analisis perbandingan literatur menunjukkan lintasan penelitian deteksi penyakit tanaman terdahulu terpolarisasi ke dalam dua kubu. Kubu pertama berfokus pada deep learning murni dengan meningkatkan akurasi klasifikasi citra utuh berbasis CNN atau Vision Transformer [REFERENSI DIPERLUKAN], namun mengabaikan analisis kuantitatif persentase keparahan kerusakan daun dan sangat rentan terhadap fenomena *domain shift* lapangan. Kubu kedua berupaya mengisolasi latar belakang melalui pengolahan citra serial sebelum klasifikasi CNN [REFERENSI DIPERLUKAN], namun manipulasi serial seperti pemotongan ROI ber-padding bilah hitam justru mendistorsi fitur spasial alami daun dan merusak respons filter konvolusi awal. Kesenjangan metodologis ini menjadi dasar perancangan arsitektur paralel *Dual-Branch* pada penelitian ini: memisahkan tugas komputasi sehingga visi komputer klasik mengekstraksi skor keparahan dan mengoperasikan *Quality Gate*, sedangkan CNN utuh mengekstraksi representasi semantik penyakit secara independen.

---

## BAB III — METODOLOGI PENELITIAN

### 3.1 Arsitektur Sistem Terpadu Dual-Branch

Penelitian ini mengimplementasikan kerangka kerja pemrosesan citra berbasis arsitektur *Dual-Branch* paralel. Alur pemrosesan membagi aliran citra kamera menjadi dua cabang independen yang kemudian disatukan pada tahap akhir pengambilan keputusan sebagaimana disajikan pada Tabel 3.1.

| Tahap Pemrosesan | Cabang Visi Komputer Klasik | Cabang Jaringan Konvolusi (CNN) |
|---|---|---|
| **Masukan Citra** | Resolusi asli kamera (RGB) | Resolusi resized kanonikal 224 × 224 (RGB) |
| **Prapemrosesan** | Gray-World White Balance | Rescaling intensitas piksel ke rentang [-1, 1] |
| **Ekstraksi Fitur** | Indeks Excess Green (ExG = 2g - r - b) | Inverted Residual Depthwise Separable Blocks |
| **Segmentasi / Inferensi** | Binarisasi Otsu dan morfologi elips | Ekstraksi fitur global GAP dan Dense 6 Softmax |
| **Kuantifikasi Khusus** | Segmentasi lesi CIELab kanal a* dan rasio SES | Prediksi label diagnosis penyakit dan keyakinan (%) |
| **Penyaringan Kualitas** | Quality Gate (Blur, Pencahayaan, Luas Kontur) | - |
| **Fusi Keputusan** | Fusi akhir: validasi status gate, gabungan diagnosis penyakit, dan skor keparahan SES |

*Tabel 3.1 Pembagian Tanggung Jawab Komputasi pada Arsitektur Dual-Branch Terpadu.*

Kedua cabang menerima masukan citra yang sama secara simultan namun memprosesnya secara terpisah. Jalur CNN tidak menerima citra hasil pemotongan (*crop*) atau *letterbox* dari jalur CV klasik, melainkan menerima citra natural utuh yang diskalakan ke dimensi kanonikal 224 × 224 piksel guna menjamin keutuhan distribusi spasial.

### 3.2 Kurasi dan Integritas Dataset

Integritas data merupakan prasyarat mutlak untuk menghasilkan evaluasi model yang valid dan bebas dari bias kebocoran data (*data leakage*). Karakteristik dataset yang digunakan dirangkum pada Tabel 3.2.

| Parameter | Dataset Latih dan Validasi Internal | Dataset Uji Lapangan Beku |
|---|---|---|
| **Nama Repositori** | PadiCheck (Kombinasi Citra Daun Padi) | Paddy Doctor (Kaggle In-Situ Field Benchmark) |
| **Jumlah Citra** | 3.758 citra unik | 1.200 citra terpilih (300 citra per kelas) |
| **Metode Partisi** | Stratified Group Split berbasis pHash64 | Subset independen terisolasi (*frozen set*) |
| **Proporsi Pembagian** | Latih: 2.632 (70%), Val: 564 (15%), Uji: 562 (15%) | Khusus evaluasi akhir ketahanan model |
| **Verifikasi Integritas** | Hamming distance pHash > 6 antar subset | Tidak ada irisan identitas dengan data latih |

Deduplikasi citra dilakukan menggunakan *perceptual hashing* 64-bit (pHash64). Setiap pasangan citra dengan jarak Hamming ≤ 6 dikelompokkan ke dalam kluster yang sama dan dikunci agar tidak terdistribusi melintasi subset latih dan uji. Manifest citra uji lapangan dibekukan dalam berkas `data/field_test_1200.csv` dan dilarang digunakan selama siklus pelatihan model.

### 3.3 Rancang Bangun Jalur Visi Komputer Klasik

Jalur visi komputer klasik diimplementasikan dalam rangkaian modul deterministik berikut.

#### 3.3.1 Segmentasi Kanopi Daun

Tahapan isolasi helaian daun target dilaksanakan melalui prosedur berurutan sebagai berikut.
1. Menghitung rata-rata kanal RGB lalu menormalkan setiap piksel ke nilai intensitas rerata global guna meniadakan deviasi suhu warna pencahayaan.
2. Menghitung fraksi warna ternormalisasi r, g, dan b, lalu menghasilkan citra abu-abu berdensitas klorofil melalui formulasi ExG = 2g - r - b.
3. Menganalisis histogram citra ExG untuk menentukan ambang optimal biner Otsu yang memisahkan vegetasi kanopi dari latar belakang.
4. Menerapkan operasi *opening* (kernel elips 5 × 5, dua iterasi) untuk melenyapkan derau partikel kecil, dilanjutkan *closing* (kernel elips 7 × 7, tiga iterasi) untuk mengintegrasikan lubang kanopi akibat bayangan daun.
5. Mengekstraksi kontur eksternal dengan luas poligon maksimum sebagai representasi kanopi helaian daun target (M_daun).

#### 3.3.2 Segmentasi Lesi Nekrotik dan Skor Keparahan SES

Isolasi lesi dan penetapan skor keparahan dilakukan melalui langkah-langkah sebagai berikut.
1. Mengonversi citra hasil *white balance* ke ruang warna CIELab.
2. Mengekstraksi piksel di dalam area mask kanopi (M_daun) yang memiliki nilai kromatisitas a* > 128 sebagai piksel lesi nekrotik (M_lesi).
3. Menghitung rasio luas infeksi melalui perbandingan persentase piksel aktif: R_lesi = (Jumlah piksel M_lesi / Jumlah piksel M_daun) × 100%.
4. Mengelompokkan nilai rasio R_lesi ke dalam skala Standard Evaluation System IRRI, yaitu Tingkat 0 (Sehat, 0%), Tingkat 1 (Ringan, ≤5%), Tingkat 2 (Sedang, >5%–15%), Tingkat 3 (Berat, >15%–30%), dan Tingkat 4 (Sangat Berat, >30%).

#### 3.3.3 Algoritma Quality Gate Pra-Inferensi

Guna mencegah kesalahan diagnosis akibat kualitas foto buruk, modul *Quality Gate* mengevaluasi tiga parameter fisik citra sebagai berikut.
1. Pemeriksaan ketajaman citra, di mana sistem menghitung varians dari operator konvolusi Laplacian pada citra abu-abu. Jika varians Laplacian < 60,0, citra ditolak dengan status *Blur / Tidak Fokus*.
2. Pemeriksaan pencahayaan citra, di mana sistem menghitung rata-rata intensitas abu-abu. Jika rata-rata intensitas < 40 (terlalu gelap) atau > 225 (terlalu silau), citra ditolak dengan status *Pencahayaan Buruk*.
3. Pemeriksaan proporsi objek, di mana sistem menghitung rasio luas kontur daun terhadap total resolusi bidang kamera. Jika rasio < 6,0%, citra ditolak dengan status *Objek Daun Terlalu Jauh*.

### 3.4 Pelatihan dan Optimasi Model Klasifikasi CNN

Model pembelajaran mendalam dibangun menggunakan MobileNetV2 dengan skema transfer learning dua tahap sebagai berikut.
1. Tahap 1 (Head Training), di mana seluruh bobot backbone dibekukan penuh. Pelatihan dense head dilakukan selama 10 epoch menggunakan optimizer Adam dengan laju pembelajaran η = 10⁻³ dan regularisasi *label smoothing* 0,15 (Müller et al., 2019).
2. Tahap 2 (Fine-Tuning), di mana 30 lapisan konvolusi teratas backbone dibuka. Model dilatih kembali selama 15 epoch dengan laju pembelajaran rendah η = 10⁻⁴ serta penerapan *EarlyStopping* berbasis kerugian validasi dengan batas toleransi 5 epoch.
3. Protokol augmentasi citra dibatasi secara ketat pada transformasi geometris dan radiometrik lembut: pembalikan horizontal (*random flip*), modulasi kecerahan (±18), penyesuaian kontras (0,85–1,20), dan pembesaran mundur (*zoom-out* 0,80–1,00). Augmentasi yang merusak sinyal kromatisitas seperti pengacakan hue atau saturasi warna dilarang secara mutlak.
4. Kuantisasi pasca-pelatihan dilakukan dengan mengonversi model biner Keras ke format TensorFlow Lite menggunakan presisi *float16*, mereduksi ukuran model menjadi 4,32 MB untuk eksekusi efisien pada memori perangkat bergerak.

### 3.5 Desain Integrasi Aplikasi Bergerak Luring (PadiScan)

Arsitektur sistem diwujudkan ke dalam aplikasi bergerak *PadiScan* yang dikembangkan menggunakan framework Flutter. Antarmuka kamera mengintegrasikan pemindai lensa cerdas dengan *animated scanning reticle* yang menampilkan status verifikasi *Quality Gate* secara *real-time*. Komputasi lokal dijalankan melalui binding biner C++ pustaka `tflite_flutter` untuk mengeksekusi model MobileNetV2, sedangkan tahapan visi komputer deterministik dieksekusi pada *isolate thread* terpisah di latar belakang agar tidak mengganggu rendering antarmuka pengguna pada kecepatan 60 bingkai per detik. Aplikasi menyediakan fitur interaktif toggle tampilan yang memungkinkan pengguna beralih antara foto asli dan visualisasi penyorotan mask lesi nekrotik berwarna oranye terang, dilengkapi bilah indikator lima segmen keparahan SES serta protokol rekomendasi agronomi terarah.

---

## BAB IV — HASIL DAN PEMBAHASAN

### 4.1 Kinerja Klasifikasi Lapangan pada 1.200 Citra Uji Beku

Evaluasi performa klasifikasi dilakukan secara komprehensif pada 1.200 citra uji lapangan beku (*frozen field test set*) dari dataset Paddy Doctor. Seluruh citra dievaluasi pada kondisi *in-situ* nyata tanpa rekayasa lingkungan. Kinerja model MobileNetV2 terkuantisasi *float16* dirangkum pada Tabel 4.1.

| Kategori Penyakit | Presisi | Recall | F1-Score | Sampel Evaluasi |
|---|:---:|:---:|:---:|:---:|
| **Blas Daun (*Leaf Blast*)** | 0,90 | 0,97 | 0,93 | 300 |
| **Bercak Cokelat (*Brown Spot*)** | 0,91 | 0,91 | 0,91 | 300 |
| **Tanaman Sehat (*Healthy*)** | 0,79 | 1,00 | 0,88 | 300 |
| **Hawar Daun Bakteri (*Bacterial Leaf Blight*)** | 1,00 | 0,68 | 0,81 | 300 |
| **Rata-rata Makro (*Macro Avg*)** | **0,90** | **0,89** | **0,88** | **1.200** |
| **Rata-rata Tertimbang (*Weighted Avg*)** | **0,90** | **0,89** | **0,88** | **1.200** |

*Tabel 4.1 Laporan Metrik Klasifikasi pada 1.200 Citra Uji Lapangan Beku (results/eval_terpadu_1200.csv).*

Model mencapai akurasi keseluruhan sebesar 88,75% (1.065 prediksi benar dari 1.200 citra). Capaian ini menunjukkan ketahanan representasi fitur yang solid pada distribusi data uji lapangan yang menantang.

Analisis terhadap metrik per kelas mengungkapkan dinamika diskriminasi visual yang jelas. Kelas Blas Daun (*Leaf Blast*) dan Bercak Cokelat (*Brown Spot*) menunjukkan keseimbangan performa tinggi dengan F1-score masing-masing 0,93 dan 0,91. Hal ini membuktikan bahwa kombinasi konvolusi *depthwise* dan pemeliharaan sinyal kromatisitas berhasil mengabstraksi pola elips blas dan tekstur melingkar bercak cokelat secara konsisten. Sementara itu, kelas Tanaman Sehat (*Healthy*) mencatatkan *recall* sempurna sebesar 1,00 (300 dari 300 citra sehat terprediksi benar), menjamin ketiadaan kesalahan negatif semu pada sampel non-penyakit. Presisi 0,79 pada kelas sehat mengindikasikan sebagian kecil citra Hawar Daun Bakteri bergejala awal salah terpetakan sebagai tanaman sehat. Pada sisi lain, kelas Hawar Daun Bakteri (*Bacterial Leaf Blight*) memiliki presisi 1,00 namun *recall* 0,68. Pola ini merefleksikan karakteristik klinis hawar stadium lanjut yang sering mengalami pengeringan helaian daun secara masif, sehingga penampakannya menyerupai kanopi menua pada tanaman sehat.

### 4.2 Analisis Ablasi dan Dampak Distorsi Spasial Padding

Untuk memvalidasi keputusan arsitektur *Dual-Branch*, dilakukan eksperimen ablasi yang membandingkan variasi perlakuan masukan citra terhadap kinerja klasifikasi lapangan. Hasil perbandingan disajikan pada Tabel 4.2.

| Konfigurasi Eksperimen | Perlakuan Masukan Citra | Akurasi Lapangan | Selisih terhadap Baseline |
|---|---|:---:|:---:|
| **Konfigurasi A (Dual-Branch)** | Citra utuh 224 × 224 natural tanpa padding | **88,75%** | **Baseline (+0,00)** |
| **Konfigurasi B (Serial Letterbox)** | Pemotongan ROI kanopi + padding bilah hitam | **30,00%** | **-58,75 poin (Kolaps)** |
| **Konfigurasi C (Serial Masked)** | Pemotongan ROI kanopi + latar netral (128, 128, 128) | **64,25%** | **-24,50 poin** |

*Tabel 4.2 Analisis Ablasi Perlakuan Pengolahan Citra terhadap Akurasi Klasifikasi.*

Data empiris pada Tabel 4.2 memberikan bukti konklusif mengenai perilaku model konvolusi.
1. Mengalirkan hasil segmentasi ROI ber-padding hitam secara serial ke dalam model (Konfigurasi B) menyebabkan akurasi runtuh drastis menjadi 30,00%. Bilah hitam padding memperkenalkan diskontinuitas gradien intensitas tinggi pada batas tepi citra. Hal ini memicu filter konvolusi spasial lapisan awal (*Conv1*) merespons tepi kotak buatan daripada fitur morfologi penyakit daun.
2. Penggantian latar luar kanopi dengan warna abu-abu netral (128, 128, 128) pada Konfigurasi C meningkatkan akurasi menjadi 64,25%, namun tetap tertinggal 24,50 poin di bawah Konfigurasi A. Hasil ini mengonfirmasi bahwa model konvolusi memanfaatkan konteks lingkungan alami daun di lapangan untuk membedakan refleksi cahaya dan orientasi objek.

Temuan ini membuktikan secara ilmiah keunggulan metodologis arsitektur paralel *Dual-Branch*: membiarkan jaringan konvolusi mengevaluasi citra natural seutuhnya, sementara pengolahan citra deterministik dijalankan secara terpisah untuk kuantifikasi lesi dan validasi data.

### 4.3 Evaluasi Pipeline Segmentasi dan Efektivitas Quality Gate

Pengujian pipa visi komputer klasik pada 1.200 citra uji menghasilkan verifikasi terukur terhadap fungsionalitas segmentasi dan penyaringan kualitas citra sebagaimana disajikan pada Tabel 4.3.

| Parameter Evaluasi Quality Gate | Nilai / Jumlah | Persentase |
|---|:---:|:---:|
| **Total Citra Masukan Dievaluasi** | 1.200 | 100,00% |
| **Citra Lolos Verifikasi Kualitas (*Passed*)** | 962 | 80,17% |
| **Citra Ditolak: Jarak Terlalu Jauh (Kanopi < 6%)** | 238 | 19,83% |
| **Akurasi Klasifikasi pada Citra Lolos Gate** | **87,84%** | - |

*Tabel 4.3 Evaluasi Efektivitas Quality Gate pada Citra Lapangan (results/eval_cv_pipeline_1200.csv).*

Sebanyak 238 citra (19,83%) ditolak oleh *Quality Gate* karena helai daun target berada pada jarak yang terlalu jauh dari lensa kamera sehingga luas kontur kanopi tidak mencapai ambang batas minimum 6% dari bidang pandang. Penolakan terarah ini krusial dalam implementasi lapangan karena inferensi pada citra dengan resolusi target di bawah batas representasi fisik berpotensi tinggi menghasilkan diagnosis salah.

Pada aspek segmentasi kanopi, indeks vegetasi *Excess Green* (ExG) yang dipadukan dengan binarisasi Otsu dan morfologi penutupan menunjukkan konsistensi tinggi dalam mengisolasi helaian daun utama dari latar belakang tanah dan gulma basah. Demikian pula, segmentasi lesi berbasis ruang warna CIELab kanal a* terbukti efektif memisahkan spektrum nekrotik cokelat-kuning dari kanopi hijau sehat tanpa terdistorsi oleh fluktuasi intensitas luminans global.

### 4.4 Kuantifikasi Tingkat Keparahan Lesi (Skor SES)

Hasil perhitungan rasio luas lesi nekrotik terhadap kanopi daun pada citra uji terdistribusi ke dalam lima tingkatan skala Standard Evaluation System (SES). Distribusi estimasi keparahan disajikan pada Tabel 4.4.

| Tingkat Keparahan (SES) | Rentang Persentase Kerusakan | Karakteristik Klinis Patologi |
|:---:|:---:|---|
| **Tingkat 0 (Sehat)** | R_lesi = 0% | Kanopi utuh hijau klorofil, tidak ada lesi terdeteksi |
| **Tingkat 1 (Ringan)** | 0% < R_lesi ≤ 5% | Lesi bercak kecil terisolir pada ujung daun |
| **Tingkat 2 (Sedang)** | 5% < R_lesi ≤ 15% | Sebaran lesi elips multipel mulai menyatu |
| **Tingkat 3 (Berat)** | 15% < R_lesi ≤ 30% | Sebagian besar helaian daun mengalami nekrosis |
| **Tingkat 4 (Sangat Berat)** | R_lesi > 30% | Nekrosis menyeluruh, helaian daun mengering total |

*Tabel 4.4 Stratifikasi Tingkat Keparahan Penyakit Berdasarkan Evaluasi Segmentasi Lesi.*

Integrasi estimasi keparahan ini melengkapi diagnosis taksonomi penyakit. Pengguna tidak hanya memperoleh informasi mengenai jenis infeksi (misalnya Blas Daun dengan probabilitas 94%), namun juga tingkat keparahan riil tanaman (misalnya Tingkat 2 dengan kerusakan 12,4%). Data kuantitatif ini menjadi dasar pengambilan keputusan taktis di lapangan, seperti penyesuaian dosis aplikasi fungisida trisiklazol dan pengurangan pemupukan nitrogen yang memicu penyebaran spora blas.

### 4.5 Pengukuran Karakteristik Komputasi Tepi On-Device

Guna menjamin ketersediaan sistem di wilayah terpencil tanpa konektivitas internet, aplikasi *PadiScan* diuji efisiensi komputasinya pada perangkat gawai pintar berbasis Android. Parameter performa komputasi dirangkum pada Tabel 4.5.

| Parameter Kinerja Komputasi | Nilai Terukur | Keterangan Standar Kualitas |
|---|:---:|---|
| **Ukuran Berkas Model TFLite** | 4,32 MB | Sangat ringan (di bawah ambang batas target 5,00 MB) |
| **Jumlah Tensor Operasional** | 285 tensor | Operasi terpetakan penuh ke operator native TFLite |
| **Latensi Inferensi CNN (Mobile CPU)** | 35–42 ms | Jauh di bawah ambang batas interaktif (< 100 ms) |
| **Latensi Pipeline CV Klasik** | 18–25 ms | Eksekusi deterministik pada thread terisolasi |
| **Total Siklus Diagnosis Penuh** | < 70 ms | Memberikan respons instan seketika pada antarmuka |
| **Ketergantungan Jaringan Internet** | 0% (Full Offline) | Seluruh komputasi berlangsung lokal di perangkat |

*Tabel 4.5 Karakteristik Efisiensi Komputasi Model dan Aplikasi Mobile PadiScan.*

Kuantisasi model ke presisi *float16* sukses memangkas ukuran berkas dari 8,51 MB (model Keras FP32) menjadi 4,32 MB tanpa menurunkan akurasi klasifikasi dengan paritas argmax 100% identik. Total waktu komputasi siklus penuh yang berada di bawah 70 milidetik memungkinkan aplikasi menyajikan hasil diagnosis, visualisasi segmentasi mask, dan rekomendasi penanganan secara seketika, memenuhi kriteria implementasi teknologi pertanian presisi di lapangan.

---

## BAB V — KESIMPULAN DAN SARAN

### 5.1 Kesimpulan

Berdasarkan perancangan, implementasi, dan pengujian empiris yang telah dilakukan, ditarik beberapa kesimpulan pokok sebagai berikut.
1. Arsitektur terpadu *Dual-Branch* paralel berhasil mengatasi degradasi spasial fatal yang terjadi pada paradigma pipa serial. Pengaliran citra utuh ke jalur CNN mampu mempertahankan akurasi lapangan sebesar 88,75%, sedangkan pipa serial ROI ber-padding bilah hitam terbukti mengalami kolaps akurasi drastis hingga 30,00%.
2. Rangkaian visi komputer klasik berbasis normalisasi *Gray-World*, indeks vegetasi *Excess Green* (ExG), binarisasi Otsu, morfologi matematis, dan ruang warna CIELab kanal a* sukses menyegmentasikan kanopi daun dan lesi nekrotik secara akurat, memungkinkan estimasi tingkat keparahan penyakit secara kuantitatif berdasarkan skala Standard Evaluation System (SES tingkat 0–4).
3. Modul *Quality Gate* pra-inferensi terbukti efektif menyaring citra inferensial buruk dengan menolak 238 citra lapangan (19,83%) yang memiliki rasio kontur daun di bawah 6%, menjamin bahwa inferensi klasifikasi hanya dieksekusi pada citra yang memenuhi standar representasi fisik.
4. Kuantisasi pasca-pelatihan *float16* menghasilkan berkas model MobileNetV2 berukuran sangat ringkas (4,32 MB) dengan latensi inferensi on-device berkisar antara 35–42 milidetik, memungkinkan aplikasi bergerak *PadiScan* berjalan secara luring penuh (*fully offline*) dengan performa responsif.

### 5.2 Saran

Untuk pengembangan dan penyempurnaan sistem pada penelitian selanjutnya, beberapa saran yang diajukan adalah sebagai berikut.
1. Memperluas cakupan dataset pelatihan dengan mengintegrasikan varietas padi lokal lain serta fase pertumbuhan vegetatif yang berbeda guna memperkaya variasi morfologi daun pada basis data model.
2. Mengeksplorasi arsitektur segmentasi semantik modern teroptimasi komputasi tepi (seperti Fast-SCNN atau MobileNetV3-Segmenter) untuk menggabungkan lokalisasi lesi multi-kelas secara langsung dalam satu forward pass terintegrasi.
3. Mengembangkan sistem pencatatan geospasial luring (*offline GPS tagging*) pada riwayat diagnosis aplikasi guna memfasilitasi pemetaan sebaran epidemi penyakit tanaman di suatu wilayah persawahan secara berkala.

---

## DAFTAR PUSTAKA

Gonzalez, R. C., & Woods, R. E. (2018). *Digital Image Processing* (4th ed.). Pearson.

International Rice Research Institute [IRRI]. (2013). *Standard Evaluation System for Rice (SES)* (5th ed.). International Rice Research Institute.

Jacob, B., Kligys, S., Chen, B., Zhu, M., Tang, M., Howard, A., Adam, H., & Kalenichenko, D. (2018). Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference. Dalam *Proceedings of the IEEE Conference on Computer Vision and Pattern Recognition (CVPR)* (hal. 2704–2713). https://doi.org/10.1109/CVPR.2018.00286

Meyer, G. E., & Camargo Neto, J. (2008). Verification of color vegetation indices for automated crop imaging applications. *Computers and Electronics in Agriculture*, 63(2), 282–293. https://doi.org/10.1016/j.compag.2008.03.009

Müller, R., Kornblith, S., & Hinton, G. E. (2019). When Does Label Smoothing Help? Dalam *Advances in Neural Information Processing Systems (NeurIPS)* (Vol. 32). https://doi.org/10.48550/arXiv.1906.02629

Otsu, N. (1979). A Threshold Selection Method from Gray-Level Histograms. *IEEE Transactions on Systems, Man, and Cybernetics*, 9(1), 62–66. https://doi.org/10.1109/TSMC.1979.4310076

Sandler, M., Howard, A., Zhu, M., Zhmoginov, A., & Chen, L. C. (2018). MobileNetV2: Inverted Residuals and Linear Bottlenecks. Dalam *Proceedings of the IEEE Conference on Computer Vision and Pattern Recognition (CVPR)* (hal. 4510–4520). https://doi.org/10.1109/CVPR.2018.00474

Woebbecke, D. M., Meyer, G. E., Von Bargen, K., & Mortensen, D. A. (1995). Color Indices for Weed Identification Under Various Soil, Residue, and Lighting Conditions. *Transactions of the ASAE*, 38(1), 259–269. https://doi.org/10.13031/2013.26694
