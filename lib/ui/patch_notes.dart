import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

Future<void> showPatchNotes(
  BuildContext context, {
  required String version,
  required String buildNumber,
}) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: EsokMotion.presentation(context),
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: EsokColors.scrim,
    builder: (context) =>
        PatchNotesSheet(version: version, buildNumber: buildNumber),
  );
}

class PatchNotesSheet extends StatelessWidget {
  const PatchNotesSheet({
    super.key,
    required this.version,
    required this.buildNumber,
  });

  final String version;
  final String buildNumber;

  static const _releases = [
    (
      version: '0.1.0-preview.17',
      date: '28 Des 2026',
      notes: [
        'Ketik “rapat 30 menit lagi” atau “gym setiap Senin jam 5 sore”. Tandai tugas penting dengan bendera.',
        'Tunda pengingat 10 menit, 30 menit, 1 jam, atau sampai besok pukul 08.00. Aktifkan lonceng untuk mengulang tiap 15 menit sampai selesai.',
        'Geser baris dari sisi kanan untuk mengubah agenda atau transaksi. Tekan lama ikon aplikasi untuk langsung menambah tugas atau transaksi.',
        'Ganti dompet langsung dari widget. Kartu punya warna baru dan bergerak saat kamu membuka aktivitasnya.',
        'Kategori mengikuti riwayat merchant. Impor otomatis bisa diurungkan dari Notifikasi transaksi.',
        'Lihat ringkasan 7 hari di Laporan dan cek kemungkinan langganan di Sampai Gajian.',
      ],
    ),
    (
      version: '0.1.0-preview.16',
      date: '28 Des 2026',
      notes: [
        'Selesaikan agenda atau tunda 10 menit dari notifikasi utama. Cek izin dan pilih pengingat awal mulai 5 menit di Setelan.',
        'Widget mendahulukan agenda yang belum selesai. Pindahkan beberapa agenda sekali jalan lewat Tutup hari.',
        'Cari agenda, catatan, dan transaksi lewat Cari semua di Hari.',
        'Gunakan Ketik cepat untuk mengisi draf transaksi. Dompet terakhir terpilih saat mencatat lagi.',
        'Ketuk kartu untuk mengangkatnya, tahan untuk mengurutkan, atau renggangkan dua jari untuk membuka tumpukan.',
        'Pilih sumber notifikasi transaksi untuk mencatat otomatis. Gmail dan transaksi meragukan masuk antrean pemeriksaan.',
        'Sampai Gajian memperkirakan batas per hari setelah tagihan dan dana cadangan.',
        'Sembunyikan nominal juga menyamarkan saldo per dompet, riwayat, pencarian, tagihan, dan Tutup hari.',
      ],
    ),
    (
      version: '0.1.0-preview.15',
      date: '20 Nov 2026',
      notes: [
        'Bilah navigasi atas dirapikan menjadi satu baris ringkas bergaya iOS 26: pil tanggal/bulan Liquid Glass mungil di kiri, tombol Tutup hari atau aksi cepat di kanan, dan judul besar (Large Title) yang bersih di bawahnya.',
        'Tab Uang kini memiliki tombol kaca melingkar untuk pencarian cepat dan tombol sembunyikan/tampilkan nominal langsung di bilah atas.',
        'Judul besar Hari Ini, Catatan, Laporan, dan Setelan kini konsisten di seluruh tab tanpa header ganda yang memakan layar.',
      ],
    ),
    (
      version: '0.1.0-preview.14',
      date: '20 Nov 2026',
      notes: [
        'Tampilan diperbarui mengikuti panduan Apple HIG / iOS 26 Liquid Glass dengan permukaan Inset Grouped, ikon SF Symbols monokrom bersih, dan kaca transparan bertepi spekular di mode Terang maupun AMOLED.',
        'Konten mengalir langsung di balik navbar kaca mengambang dengan animasi spring yang lebih luwes dan transisi layar Cupertino.',
        'Buat dompet baru kini bisa langsung dilakukan dari layar Catat transaksi tanpa perlu keluar ke Setelan, dan langsung terpilih otomatis.',
        'Rencana Sampai Gajian, Kelola Dompet, Laporan, dan Setelan diperbarui memakai kartu grup dan kontrol segmen yang seragam.',
      ],
    ),
    (
      version: '0.1.0-preview.13',
      date: '19 Nov 2026',
      notes: [
        'Grafik Laporan menampilkan selisih arus kas per hari atau bulan. Ketuk atau geser untuk melihat nominal pemasukan dan pengeluaran.',
        'Sampai Gajian punya satu tombol Tambah tagihan di bawah. Tagihan di luar perkiraan bisa dibuka dari halaman yang sama.',
      ],
    ),
    (
      version: '0.1.0-preview.12',
      date: '19 Nov 2026',
      notes: [
        'Navbar, tombol tambah, menu, dan aksi editor kini memakai kaca netral yang senada di Terang dan AMOLED.',
        'Uang memisahkan saldo dompet dan arus kas bulan. Laporan punya grafik 6 bulan dan harian dengan nominal pilihan di atas grafik.',
        'Filter transaksi memakai kalender Hari. Daftar dompet dan panel Setelan lebih mudah dipakai pada layar pendek atau teks besar.',
        'Widget Agenda menyesuaikan isi dengan ukuran. Widget Uang menandai ringkasan yang perlu diperbarui.',
        'Agenda yang sudah dicentang dari aplikasi atau widget berhenti mengirim pengingat. Jadwal berikutnya tetap aktif.',
      ],
    ),
    (
      version: '0.1.0-preview.11',
      date: '18 Nov 2026',
      notes: [
        'Hari dibuka ke Agenda. Catatan punya tampilan kotak atau daftar dan pilihan urutan.',
        'Jadwalkan catatan untuk memindahkannya ke Agenda dengan pengingat opsional.',
        'Sampai Gajian di Uang memperkirakan sisa saldo setelah tagihan dari jadwal yang kamu atur.',
        'Riwayat transaksi bisa difilter berdasarkan tanggal melalui kalender.',
        'Foto struk yang dibagikan ke Oh My Esok masuk sebagai draf dan bisa dibuka dari Tutup hari.',
      ],
    ),
    (
      version: '0.1.0-preview.9',
      date: '18 Nov 2026',
      notes: [
        'Ketuk pengingat hari ini di widget Agenda untuk mencentang atau membatalkan centang.',
        'Tugas selesai tetap terlihat dan judulnya dicoret. Jadwal berikutnya ditampilkan terpisah.',
      ],
    ),
    (
      version: '0.1.0-preview.8',
      date: '18 Nov 2026',
      notes: [
        'Agenda bisa diulang setiap hari, Senin–Jumat, mingguan, atau pada hari pilihan.',
        'Widget Agenda menampilkan progres hari ini, pintasan tambah, dan jadwal berikutnya.',
        'Cari transaksi dari semua bulan lewat catatan, kategori, atau nama dompet.',
        'Edit catatan transaksi lama mempertahankan dompet, kategori, jam, dan tanda nominal.',
        'Pembaruan berikutnya bisa memilih paket yang sesuai perangkat untuk unduhan lebih kecil.',
      ],
    ),
    (
      version: '0.1.0-preview.7',
      date: '17 Nov 2026',
      notes: [
        'Ikon navbar monokrom, dengan garis sedikit lebih tebal pada tab aktif.',
        'Pilih ikon saat membuat kategori atau ubah ikon kategori langsung dari Catat.',
        'Catat menampilkan dua baris kategori dan sebagian baris berikutnya saat pilihan masih bisa digulir.',
        'Keypad angka kembali dari bawah setelah keyboard teks menutup, tanpa melepas draf catatan atau kategori.',
      ],
    ),
    (
      version: '0.1.0-preview.6',
      date: '17 Nov 2026',
      notes: [
        'Menahan tab tidak lagi menampilkan lapisan abu-abu. Penanda navbar meluncur dengan awal yang lebih lembut.',
        'Tanggal dan bulan sejajar di tengah pada Hari, Uang, dan Laporan, dengan satu panah di setiap sisi.',
        'Ketuk tanggal untuk membuka kalender, atau ketuk bulan untuk memilih bulan dan tahun pada Uang dan Laporan.',
      ],
    ),
    (
      version: '0.1.0-preview.5',
      date: '17 Nov 2026',
      notes: [
        'Penanda tab meluncur di dalam navbar dan tetap mulus saat arah ketukan berubah.',
        'Tab Uang memisahkan saldo, dompet, dan riwayat. Filter jenis dan urutan hanya mengubah riwayat.',
        'Dompet dan kategori punya pilihan ikon yang tersimpan, termasuk saat cadangan dipulihkan.',
        'Hari menampilkan progres agenda, Setelan dikelompokkan, dan warna aksen mengikuti garis ikon.',
      ],
    ),
    (
      version: '0.1.0-preview.4',
      date: '17 Nov 2026',
      notes: [
        'Tema Gelap memakai latar AMOLED hitam dan kontrol abu netral.',
        'Tombol tambah muncul dari sisi navbar tanpa mengubah ukuran dan posisi dock.',
        'Cari dan pilih model pindai dari daftar Google di Setelan.',
        'Riwayat lebih mudah dipindai, dan ekspor membedakan tabel CSV dari cadangan JSON.',
      ],
    ),
    (
      version: '0.1.0-preview.3',
      date: '17 Nov 2026',
      notes: [
        'Navbar glass kini memiliki empat tab: Hari, Uang, Laporan, dan Setelan.',
        'Tambah catatan dan transaksi dari bagian bawah layar.',
        'Laporan membandingkan pemasukan dan pengeluaran dengan grafik volume interaktif.',
        'Nominal pemasukan dan pengeluaran memakai warna biru dan oranye sesuai tema.',
      ],
    ),
    (
      version: '0.1.0-preview.2',
      date: '16 Nov 2026',
      notes: [
        'Tab Uang langsung mengikuti tema Terang atau Gelap.',
        'Judul tab konsisten, navigasi lebih dekat ke bawah, dan aksen teal dipakai seperlunya.',
        'Kolom Catatan transaksi tetap bisa diketik saat keyboard terbuka.',
      ],
    ),
    (
      version: '0.1.0-preview.1',
      date: '16 Nov 2026',
      notes: [
        'Oh My Esok: tema monokrom terang dan gelap dengan navigasi mengambang.',
        'Tutup Hari merangkum catatan dan arus kas, lalu membantu menjadwalkan ulang catatan yang belum selesai.',
        'Pindai struk mempertahankan teks barang dan menampilkan hasil untuk diperiksa sebelum diterapkan ke draf.',
        'Pembaruan APK dari GitHub, dengan pemeriksaan integritas dan konfirmasi Android.',
        'Dipasang berdampingan dengan Esok; cadangan JSON dan pemulihan diperkuat.',
      ],
    ),
    (
      version: '1.9.4',
      date: '16 Nov 2026',
      notes: [
        'Widget tugas bisa di-scroll, jadi semua catatan bisa dilihat dan dicentang tanpa membuka aplikasi.',
      ],
    ),
    (
      version: '1.9.3',
      date: '16 Nov 2026',
      notes: [
        'Suara khusus saat semua tugas di satu hari selesai, bisa diatur di Setelan → Suara.',
      ],
    ),
    (
      version: '1.9.2',
      date: '16 Nov 2026',
      notes: [
        'Bunyi centang di widget mengikuti nada yang dipilih, termasuk suara impor dan pilihan Diam.',
      ],
    ),
    (
      version: '1.9.1',
      date: '16 Nov 2026',
      notes: [
        'Rute widget memakai action HomeWidget: +/badan widget uang dan judul widget tugas membuka layar yang benar.',
        'Cadangan otomatis memberi umpan balik, memverifikasi berkas, dan menyediakan jalur simpan manual.',
      ],
    ),
    (
      version: '1.9.0',
      date: '16 Nov 2026',
      notes: [
        'Pindai AI mengisi arah Keluar/Masuk dan bisa memilih baris dari mutasi ganda.',
        'Rincian barang struk disimpan terpisah dari catatan ringkas.',
        'Widget memilih hari terdekat yang punya catatan dan membuka layar yang tepat saat diketuk.',
        'Perbaikan transaksi hasil pindai yang tidak terlihat setelah disimpan.',
        'Perbaikan tinggi kolom catatan agar sejajar dengan pill dompet.',
      ],
    ),
    (
      version: '1.8.0',
      date: '14 Nov 2026',
      notes: [
        'Cadangan otomatis harian ke Download/Esok/esok-backup.json.',
        'Cadangan hanya ditulis bila data berubah.',
        'Pulihkan cadangan saat aplikasi dipasang ulang.',
      ],
    ),
    (
      version: '1.6.0',
      date: '14 Nov 2026',
      notes: [
        'Efek suara untuk centang tugas, transaksi, dan widget.',
        'Halaman Suara: pilih nada pengingat, centang, dan saldo masuk/keluar.',
        'Impor berkas suara sendiri dari penyimpanan.',
        'Kirim notifikasi tes dari halaman Suara.',
      ],
    ),
    (
      version: '1.5.0',
      date: '14 Nov 2026',
      notes: [
        'Total dana di tab Uang; saldo per dompet dihitung dari dana awal + transaksi.',
        'Ubah dana awal dan koreksi saldo dari Sumber dana.',
        'Koreksi saldo tidak mengubah laporan masuk/keluar bulanan.',
      ],
    ),
    (
      version: '1.4.0',
      date: '14 Nov 2026',
      notes: [
        'Widget uang 2×2 dan 4×1: pengeluaran hari ini dan bulan ini.',
        'Sembunyikan nominal di widget lewat Setelan → Widget.',
        'Widget mengikuti tema terang/gelap sistem Android.',
      ],
    ),
    (
      version: '1.3.0',
      date: '14 Nov 2026',
      notes: [
        'Tiga tab: Hari, Uang, dan Setelan.',
        'Tema Terang · Sistem · Gelap, berlaku seketika dan tersimpan.',
        'Nominal keluar merah, masuk hijau; tanda +/− selalu ada.',
        'Ikon kategori, kategori Minuman, dan fallback huruf.',
        'Form transaksi baru: grid kategori, dompet + catatan, dan aksi bawah.',
        'Pengingat awal bisa diatur 30 menit sampai 1 hari.',
      ],
    ),
    (
      version: '1.2.0',
      date: '14 Nov 2026',
      notes: [
        'Tab Uang: catat pengeluaran, pemasukan, dan pindah antar dompet.',
        'Ringkasan bulanan, riwayat per hari, dan ringkasan uang di tab Hari.',
        'Kategori dan sumber dana bisa ditambah langsung dari form.',
        'Ekspor/impor JSON, ekspor CSV, dan hapus semua data.',
        'Tanggal terpilih di pemilih tanggal memakai outline, angkanya tetap terbaca.',
      ],
    ),
    (
      version: '1.1.0',
      date: '14 Nov 2026',
      notes: [
        'Fokus pada catatan meminta ulang keyboard, membantu saat Gboard sempat tidak muncul.',
        'Pengingat waktu tidak mengubah status tugas. Centang tetap manual.',
        'Menu izin notifikasi dihapus; izin diminta sekali lewat dialog Android.',
        'Pemilih jam baru dengan roda jam dan menit.',
        'Menu catatan rilis ini.',
      ],
    ),
    (
      version: '1.0.0',
      date: '13 Nov 2026',
      notes: [
        'Rilis awal: daftar harian, quick add, kalender, notifikasi, dan widget.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: EsokColors.canvas,
        borderRadius: EsokColors.sheetRadius,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: EsokColors.handle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Catatan rilis',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.01,
                        color: EsokColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    color: EsokColors.muted,
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: EsokColors.soft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Versi $version ($buildNumber)',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: EsokColors.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              for (var i = 0; i < _releases.length; i++) ...[
                if (i > 0) const SizedBox(height: 22),
                _ReleaseBlock(
                  version: _releases[i].version,
                  date: _releases[i].date,
                  notes: _releases[i].notes,
                  isLatest: i == 0,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReleaseBlock extends StatelessWidget {
  const _ReleaseBlock({
    required this.version,
    required this.date,
    required this.notes,
    required this.isLatest,
  });

  final String version;
  final String date;
  final List<String> notes;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              version,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: EsokColors.ink,
              ),
            ),
            if (isLatest)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: EsokColors.lateSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Terbaru',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: EsokColors.accent,
                  ),
                ),
              ),
            Text(
              date,
              style: TextStyle(fontSize: 11.5, color: EsokColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.only(top: 8, right: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: EsokColors.muted,
                  ),
                ),
                Expanded(
                  child: Text(
                    note,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: EsokColors.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
