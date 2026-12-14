(() => {
  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];

  /* ---------- topbar ---------- */
  const topbar = $('#topbar');
  const setStuck = () => topbar.classList.toggle('is-stuck', window.scrollY > 40);
  setStuck();
  addEventListener('scroll', setStuck, { passive: true });

  /* ---------- reveal on scroll ---------- */
  const items = $$('.reveal');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

  if (reduced || !('IntersectionObserver' in window)) {
    items.forEach(el => el.classList.add('in'));
  } else {
    const io = new IntersectionObserver((entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add('in');
        io.unobserve(entry.target);
      }
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
    items.forEach(el => io.observe(el));
  }

  /* ---------- saring penyakit ---------- */
  const chips = $$('[data-filter]');
  const cards = $$('.dcard');
  const status = $('#filter-status');
  const labels = { all: 'kondisi', jamur: 'penyakit jamur', bakteri: 'penyakit bakteri', sehat: 'kondisi sehat' };

  chips.forEach(chip => {
    chip.addEventListener('click', () => {
      const filter = chip.dataset.filter;
      chips.forEach(c => {
        const on = c === chip;
        c.classList.toggle('is-on', on);
        c.setAttribute('aria-pressed', String(on));
      });

      let shown = 0;
      cards.forEach(card => {
        const show = filter === 'all' || card.dataset.type === filter;
        card.hidden = !show;
        if (show) shown++;
      });

      status.textContent = `Menampilkan ${shown} ${labels[filter]}.`;
    });
  });

  /* ---------- rincian penyakit ---------- */
  const detail = $('#detail');
  const fields = {
    img: $('#detail-img'),
    badge: $('#detail-badge'),
    badgeIco: $('#detail-badge-ico use'),
    kind: $('#detail-kind'),
    kicker: $('#detail-kicker'),
    title: $('#detail-title'),
    lead: $('#detail-lead'),
    facts: $('#detail-facts'),
    signs: $('#detail-signs'),
    steps: $('#detail-steps'),
    note: $('#detail-note')
  };

  const diseases = {
    sehat: {
      kind: 'Sehat',
      badge: 'dbadge-ok',
      icon: '#i-sprout',
      img: 'landing/img/padi-sehat.webp',
      alt: 'Rumpun padi hijau sehat tanpa bercak.',
      kicker: 'Tidak perlu disemprot',
      title: 'Padi sehat',
      lead: 'Daun hijau rata dari pangkal ke ujung, tanpa bercak atau tepi mengering. Ini kondisi yang ingin dijaga.',
      facts: [['Status', 'Sehat'], ['Tindakan', 'Jaga hara'], ['Cek ulang', '7 hari']],
      signs: [
        'Warna hijau merata, tanpa bercak cokelat atau abu-abu.',
        'Tepi daun utuh, tidak mengering atau menggulung.',
        'Daun tegak dan lebar; malai terisi penuh saat panen.'
      ],
      steps: [
        'Jaga pengairan bergilir, jangan sampai tergenang terus-menerus.',
        'Pupuk berimbang; jangan menambah nitrogen tanpa melihat kondisi tanaman.',
        'Periksa seminggu sekali, terutama setelah hujan dan saat pagi berembun.',
        'Tidak perlu fungisida selama tidak ada gejala penyakit.'
      ],
      note: 'Foto daun sehat juga berguna: simpan sebagai pembanding ketika bercak mulai muncul.'
    },
    blas: {
      kind: 'Jamur',
      badge: '',
      icon: '#i-bug',
      img: 'landing/img/blas-daun.webp',
      alt: 'Daun padi dengan bercak belah ketupat cokelat akibat blas.',
      kicker: 'Paling sering saat cuaca lembap',
      title: 'Blas daun',
      lead: 'Bercak berbentuk belah ketupat dengan pusat keabu-abuan dan tepi cokelat. Pada serangan berat, daun mengering sebelum malai terisi.',
      facts: [['Jenis', 'Jamur'], ['Menyebar', 'Angin & embun'], ['Tindakan', '1–2 hari']],
      signs: [
        'Bercak kecil lonjong seperti belah ketupat, pusat abu-abu, tepi cokelat.',
        'Bercak bisa bergabung hingga menutup sebagian besar helai daun.',
        'Muncul saat daun berembun, cuaca lembap, dan tanaman terlalu rapat.',
        'Pada malai, leher malai bisa membusuk lalu patah (blas leher).'
      ],
      steps: [
        'Buang dan kubur daun yang terserang berat; jangan menumpuknya di pematang.',
        'Kurangi pupuk nitrogen berlebih dan jaga jarak tanam agar daun cepat kering.',
        'Jika serangan meluas, gunakan fungisida sesuai label dan anjuran penyuluh.',
        'Catat petak yang terserang; pertimbangkan varietas tahan blas musim berikutnya.'
      ],
      note: 'Blas menyebar lewat spora yang terbawa angin. Satu petak yang dibiarkan bisa menjadi sumber infeksi petak sebelah.'
    },
    hawar: {
      kind: 'Bakteri',
      badge: 'dbadge-bac',
      icon: '#i-bacteria',
      img: 'landing/img/hawar-daun-bakteri.webp',
      alt: 'Petak padi menguning dan mengering akibat hawar daun bakteri.',
      kicker: 'Fungisida tidak menyembuhkan',
      title: 'Hawar daun bakteri',
      lead: 'Ujung atau tepi daun membasah, menguning, lalu mengering. Tepi lesi bergelombang dan sering terlihat garis kuning di batas jaringan sehat.',
      facts: [['Jenis', 'Bakteri'], ['Menyebar', 'Air & luka'], ['Tindakan', 'Segera']],
      signs: [
        'Bercak basah kehijauan di ujung daun, lalu menguning dan mengering.',
        'Tepi lesi bergelombang; ada garis kuning antara bagian sakit dan sehat.',
        'Sering muncul setelah hujan lebat, angin kencang, atau genangan air.',
        'Daun muda bisa layu dan menggulung; serangan berat seperti terbakar.'
      ],
      steps: [
        'Perbaiki drainase; buang air menggenang dan jangan alirkan air dari petak sakit.',
        'Hindari melukai daun saat penyiangan atau pemupukan; bakteri masuk lewat luka.',
        'Jangan menyemprot fungisida — tidak bekerja pada bakteri dan hanya membuang biaya.',
        'Buang sisa tanaman sakit dan konsultasikan penanganan lanjutan ke penyuluh.'
      ],
      note: 'Hawar bakteri mudah terbawa air irigasi dan alat yang dipakai bersama. Bersihkan alat sebelum pindah petak.'
    },
    bercak: {
      kind: 'Jamur',
      badge: '',
      icon: '#i-bug',
      img: 'landing/img/bercak-cokelat.webp',
      alt: 'Dua helai daun padi dengan banyak bercak cokelat bulat.',
      kicker: 'Sering muncul di daun tua',
      title: 'Bercak cokelat',
      lead: 'Bercak bulat kecil berwarna cokelat dengan halo kuning, tersebar di permukaan daun. Biasanya mulai dari daun tua dan sering berkaitan dengan hara yang tidak seimbang.',
      facts: [['Jenis', 'Jamur'], ['Muncul', 'Daun tua'], ['Tindakan', 'Perbaiki hara']],
      signs: [
        'Bercak bulat atau oval kecil, cokelat tua, dengan lingkaran kuning di sekelilingnya.',
        'Tersebar acak di daun tua; pada serangan berat bercak bergabung.',
        'Lebih parah saat tanaman kekurangan kalium atau pupuk tidak seimbang.',
        'Daun bisa mengering dan mati lebih cepat dari ujung.'
      ],
      steps: [
        'Perbaiki pemupukan: cukupi kalium, hindari nitrogen berlebihan.',
        'Jaga pengairan agar tidak selalu lembap dan tanaman tidak terlalu rapat.',
        'Buang daun yang terserang berat; jangan dibiarkan di petak.',
        'Jika meluas, gunakan fungisida sesuai label dan anjuran penyuluh.'
      ],
      note: 'Menambah semprotan tanpa memperbaiki pupuknya jarang menolong. Periksa dulu kondisi hara dan air.'
    }
  };

  let lastTrigger = null;

  function fillList(el, values) {
    el.replaceChildren(...values.map(text => {
      const li = document.createElement('li');
      li.textContent = text;
      return li;
    }));
  }

  function openDetail(key, trigger) {
    const data = diseases[key];
    if (!data) return;
    lastTrigger = trigger || document.activeElement;

    fields.img.src = data.img;
    fields.img.alt = data.alt;
    fields.badge.className = `dbadge ${data.badge}`.trim();
    fields.badgeIco.setAttribute('href', data.icon);
    fields.kind.textContent = data.kind;
    fields.kicker.textContent = data.kicker;
    fields.title.textContent = data.title;
    fields.lead.textContent = data.lead;

    fields.facts.replaceChildren(...data.facts.map(([label, value]) => {
      const box = document.createElement('div');
      const k = document.createElement('span');
      const v = document.createElement('span');
      k.className = 'fact-k';
      v.className = 'fact-v';
      k.textContent = label;
      v.textContent = value;
      box.append(k, v);
      return box;
    }));

    fillList(fields.signs, data.signs);
    fillList(fields.steps, data.steps);
    fields.note.textContent = data.note;

    detail.showModal();
    document.documentElement.classList.add('is-modal');
    $('.modal-card', detail).scrollTop = 0;
  }

  function closeDetail() {
    if (!detail.open) return;
    detail.close();
  }

  document.addEventListener('click', (event) => {
    const opener = event.target.closest('[data-open]');
    if (opener) {
      event.preventDefault();
      openDetail(opener.dataset.open, opener);
      return;
    }

    const closer = event.target.closest('[data-close]');
    if (closer && detail.open) closeDetail();
  });

  detail.addEventListener('click', (event) => {
    if (event.target === detail) closeDetail();
  });

  detail.addEventListener('close', () => {
    document.documentElement.classList.remove('is-modal');
    if (lastTrigger && document.contains(lastTrigger)) {
      lastTrigger.focus({ preventScroll: true });
    }
  });
})();
