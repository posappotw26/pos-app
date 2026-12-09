import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database_lokal.dart';
import '../model/model_diskon.dart';
import '../model/model_transaksi.dart';
import 'layanan_toko.dart';
import 'util_keamanan.dart';

enum PeriodeLaporan { hari, minggu, bulan, tahun }

class TitikGrafik {
  const TitikGrafik({
    required this.label,
    required this.nilai,
    this.jumlahTransaksi = 0,
    this.jumlahItem = 0,
  });
  final String label;
  final int nilai;
  final int jumlahTransaksi;
  final int jumlahItem;
}

class RingkasanShift {
  const RingkasanShift({
    required this.totalOmset,
    required this.jumlahTransaksi,
    required this.totalItemTerjual,
    required this.omsetTunai,
    required this.omsetQris,
  });

  final int totalOmset;
  final int jumlahTransaksi;
  final int totalItemTerjual;
  final int omsetTunai;
  final int omsetQris;
}

class ProdukTerlaris {
  const ProdukTerlaris({
    required this.namaProduk,
    required this.jumlahTerjual,
    required this.totalOmzet,
  });
  final String namaProduk;
  final int jumlahTerjual;
  final int totalOmzet;
}

class RingkasanLaporan {
  const RingkasanLaporan({
    required this.totalOmzet,
    required this.jumlahTransaksi,
    required this.omzetTunai,
    required this.omzetQris,
    required this.transaksiTunai,
    required this.transaksiQris,
    required this.titikGrafik,
    required this.produkTerlaris,
    required this.daftarTransaksi,
  });

  final int totalOmzet;
  final int jumlahTransaksi;
  final int omzetTunai;
  final int omzetQris;
  final int transaksiTunai;
  final int transaksiQris;
  final List<TitikGrafik> titikGrafik;
  final List<ProdukTerlaris> produkTerlaris;
  final List<Transaksi> daftarTransaksi;
}

/// Layanan transaksi kasir, pending order, shift, void, & laporan penjualan (Offline-First).
class LayananKasir {
  LayananKasir._();

  static final LayananKasir instansi = LayananKasir._();
  final DatabaseLokal _lokal = DatabaseLokal.instansi;

  SupabaseClient get _supabase => Supabase.instance.client;

  // =========================================================
  // SHIFT KASIR (100% OFFLINE-READY)
  // =========================================================

  Future<ShiftKasir> mulaiShift({
    required String cabangId,
    required String ownerId,
    String? karyawanId,
    required String namaKasir,
    required String peran,
  }) async {
    final shift = ShiftKasir(
      id: UtilKeamanan.buatUuid(),
      cabangId: cabangId,
      ownerId: ownerId,
      karyawanId: karyawanId,
      namaKasir: namaKasir,
      peran: peran,
      waktuMulai: DateTime.now().toIso8601String(),
      status: 'aktif',
    );
    await _lokal.simpanShift(shift);
    await _simpanAtauAntreShift(shift);

    await LayananToko.instansi.tambahNotifikasi(
      ownerId: ownerId,
      cabangId: cabangId,
      targetPeran: 'owner',
      judul: 'Shift Kasir Dibuka',
      pesan: '$namaKasir mulai membuka shift kasir.',
      tipe: 'info',
    );
    return shift;
  }

  Future<void> akhiriShift(ShiftKasir shift) async {
    final selesai = ShiftKasir(
      id: shift.id,
      cabangId: shift.cabangId,
      ownerId: shift.ownerId,
      karyawanId: shift.karyawanId,
      namaKasir: shift.namaKasir,
      peran: shift.peran,
      waktuMulai: shift.waktuMulai,
      waktuSelesai: DateTime.now().toIso8601String(),
      status: 'selesai',
    );
    await _lokal.simpanShift(selesai);
    await _simpanAtauAntreShift(selesai);

    await LayananToko.instansi.tambahNotifikasi(
      ownerId: shift.ownerId,
      cabangId: shift.cabangId,
      targetPeran: 'owner',
      judul: 'Shift Kasir Ditutup',
      pesan: '${shift.namaKasir} telah mengakhiri shift kasir.',
      tipe: 'info',
    );
  }

  Future<void> _simpanAtauAntreShift(ShiftKasir shift) async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online && _supabase.auth.currentUser != null) {
      try {
        await _supabase.from('shift_kasir').upsert(shift.keMap());
        return;
      } catch (_) {}
    }
    await _lokal.tambahAntreanSync(
      tabelTujuan: 'shift_kasir',
      aksi: 'upsert',
      dataId: shift.id,
      payload: shift.keMap(),
    );
  }

  // =========================================================
  // PESANAN PENDING
  // =========================================================

  Future<PesananPending> simpanPending({
    required String cabangId,
    required String label,
    required List<ItemKeranjang> items,
    String? diskonId,
  }) async {
    final pending = PesananPending(
      id: UtilKeamanan.buatUuid(),
      cabangId: cabangId,
      label: label.trim().isEmpty
          ? 'Pending ${DateTime.now().hour.toString().padLeft(2, "0")}:${DateTime.now().minute.toString().padLeft(2, "0")}'
          : label.trim(),
      daftarItem: items,
      diskonId: diskonId,
      dibuatPada: DateTime.now().toIso8601String(),
    );
    await _lokal.simpanPesananPending(pending);
    return pending;
  }

  Future<List<PesananPending>> ambilDaftarPending(String cabangId) {
    return _lokal.ambilPesananPending(cabangId);
  }

  Future<void> hapusPending(String id) => _lokal.hapusPesananPending(id);

  // =========================================================
  // TRANSAKSI PENJUALAN & VOID
  // =========================================================

  Future<Transaksi> selesaikanTransaksi({
    required String brandId,
    required String cabangId,
    required String ownerId,
    String? shiftId,
    required String namaKasir,
    required String peranKasir,
    required List<ItemKeranjang> daftarItem,
    Diskon? diskonDipilih,
    required String metodeBayar, // 'tunai' | 'qris'
    required int uangDiterima,
  }) async {
    final subtotal = daftarItem.fold(0, (sum, item) => sum + item.subtotal);
    final potongan = diskonDipilih?.hitungPotongan(subtotal) ?? 0;
    final totalBayar = (subtotal - potongan).clamp(0, subtotal);
    final kembalian =
        metodeBayar == 'tunai' ? (uangDiterima - totalBayar).clamp(0, 1 << 30) : 0;

    var trx = Transaksi(
      id: UtilKeamanan.buatUuid(),
      nomorStruk: UtilKeamanan.buatNomorStruk(),
      brandId: brandId,
      cabangId: cabangId,
      ownerId: ownerId,
      shiftId: shiftId,
      namaKasir: namaKasir,
      peranKasir: peranKasir,
      daftarItem: daftarItem,
      subtotal: subtotal,
      namaDiskon: diskonDipilih?.nama,
      potonganDiskon: potongan,
      totalBayar: totalBayar,
      metodeBayar: metodeBayar,
      uangDiterima: metodeBayar == 'tunai' ? uangDiterima : totalBayar,
      kembalian: kembalian,
      status: 'selesai',
      sudahTersinkron: false,
      dibuatPada: DateTime.now().toIso8601String(),
    );

    bool tersinkron = false;
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online && _supabase.auth.currentUser != null) {
      try {
        await _supabase.from('transaksi').upsert(trx.keMapRemote());
        tersinkron = true;
      } catch (_) {}
    }

    if (!tersinkron) {
      await _lokal.tambahAntreanSync(
        tabelTujuan: 'transaksi',
        aksi: 'upsert',
        dataId: trx.id,
        payload: trx.keMapRemote(),
      );
    }

    trx = trx.salinDengan(sudahTersinkron: tersinkron);
    await _lokal.simpanTransaksi(trx);

    await LayananToko.instansi.tambahNotifikasi(
      ownerId: ownerId,
      brandId: brandId,
      cabangId: cabangId,
      targetPeran: 'semua',
      judul: 'Transaksi ${trx.nomorStruk}',
      pesan:
          '${UtilKeamanan.formatRupiah(trx.totalBayar)} (${metodeBayar.toUpperCase()}) oleh $namaKasir.',
      tipe: 'transaksi',
    );

    return trx;
  }

  Future<Transaksi> voidTransaksi({
    required Transaksi transaksi,
    required String alasan,
  }) async {
    final terbaru = transaksi.salinDengan(
      status: 'void',
      alasanVoid: alasan.trim().isEmpty ? 'Dibatalkan oleh Owner' : alasan.trim(),
    );
    await _lokal.simpanTransaksi(terbaru);

    final online = await UtilKeamanan.cekKoneksiInternet();
    bool terkirim = false;
    if (online && _supabase.auth.currentUser != null) {
      try {
        await _supabase.from('transaksi').update({
          'status': 'void',
          'alasan_void': terbaru.alasanVoid,
        }).eq('id', terbaru.id);
        terkirim = true;
      } catch (_) {}
    }

    if (!terkirim) {
      await _lokal.tambahAntreanSync(
        tabelTujuan: 'transaksi',
        aksi: 'update',
        dataId: terbaru.id,
        payload: {
          'status': 'void',
          'alasan_void': terbaru.alasanVoid,
        },
      );
    }
    return terbaru;
  }

  /// Menghitung omzet hari ini untuk Greeting Card di Tab Home Owner.
  Future<int> hitungOmzetHariIni({String? brandId, String? cabangId}) async {
    final semua =
        await _lokal.ambilTransaksi(brandId: brandId, cabangId: cabangId);
    final kini = DateTime.now();
    int total = 0;
    for (final trx in semua) {
      if (trx.apakahVoid) continue;
      final dt = DateTime.tryParse(trx.dibuatPada)?.toLocal();
      if (dt != null &&
          dt.year == kini.year &&
          dt.month == kini.month &&
          dt.day == kini.day) {
        total += trx.totalBayar;
      }
    }
    return total;
  }

  /// Menghitung ringkasan hasil penjualan khusus untuk 1 shift aktif tertentu
  /// (terisolasi per shift & kasir agar tidak tercampur dengan shift lain di hari yang sama).
  Future<RingkasanShift> hitungRingkasanShift(ShiftKasir shift) async {
    final semua = await _lokal.ambilTransaksi(cabangId: shift.cabangId);
    final waktuMulai = DateTime.tryParse(shift.waktuMulai)?.toLocal();
    final waktuSelesai = shift.waktuSelesai != null
        ? DateTime.tryParse(shift.waktuSelesai!)?.toLocal()
        : null;
    final namaShiftNorm = shift.namaKasir.trim().toLowerCase();

    int totalOmset = 0;
    int jumlahTrx = 0;
    int totalItem = 0;
    int tunai = 0;
    int qris = 0;

    for (final trx in semua) {
      if (trx.apakahVoid) continue;

      final punyaShiftId = trx.shiftId != null && trx.shiftId!.isNotEmpty;
      if (punyaShiftId) {
        // Isolasi ketat: transaksi yang terikat ke shift lain tidak boleh masuk.
        if (trx.shiftId != shift.id) continue;
      } else {
        // Fallback hanya untuk transaksi lama tanpa shift_id: wajib cocok kasir, peran, & rentang waktu.
        final dt = DateTime.tryParse(trx.dibuatPada)?.toLocal();
        final cocokWaktu = waktuMulai != null &&
            dt != null &&
            !dt.isBefore(waktuMulai) &&
            (waktuSelesai == null || !dt.isAfter(waktuSelesai));
        final cocokKasir = trx.peranKasir == shift.peran &&
            trx.namaKasir.trim().toLowerCase() == namaShiftNorm;
        if (!cocokWaktu || !cocokKasir) continue;
      }

      jumlahTrx++;
      totalOmset += trx.totalBayar;
      if (trx.metodeBayar == 'qris') {
        qris += trx.totalBayar;
      } else {
        tunai += trx.totalBayar;
      }
      for (final item in trx.daftarItem) {
        totalItem += item.jumlah;
      }
    }

    return RingkasanShift(
      totalOmset: totalOmset,
      jumlahTransaksi: jumlahTrx,
      totalItemTerjual: totalItem,
      omsetTunai: tunai,
      omsetQris: qris,
    );
  }

  // =========================================================
  // LAPORAN PENJUALAN (HARI / MINGGU / BULAN / TAHUN)
  // =========================================================

  Future<RingkasanLaporan> buatLaporan({
    required String brandId,
    String? cabangId, // null = gabungan semua cabang dalam 1 Brand
    required PeriodeLaporan periode,
    required DateTime tanggalAcuan,
    String? filterNamaKasir,
    int? batasHariTerakhir,
  }) async {
    final semua =
        await _lokal.ambilTransaksi(brandId: brandId, cabangId: cabangId);

    final namaFilterNorm = filterNamaKasir?.trim().toLowerCase();
    final kini = DateTime.now();
    final batasAwalHari = batasHariTerakhir != null
        ? DateTime(kini.year, kini.month, kini.day)
            .subtract(Duration(days: batasHariTerakhir - 1))
        : null;

    final tersaring = semua.where((trx) {
      if (namaFilterNorm != null && namaFilterNorm.isNotEmpty) {
        if (trx.peranKasir != 'staff' ||
            trx.namaKasir.trim().toLowerCase() != namaFilterNorm) {
          return false;
        }
      }
      final dt = DateTime.tryParse(trx.dibuatPada)?.toLocal();
      if (dt == null) return false;
      if (batasAwalHari != null) {
        return !dt.isBefore(batasAwalHari);
      }
      switch (periode) {
        case PeriodeLaporan.hari:
          return dt.year == tanggalAcuan.year &&
              dt.month == tanggalAcuan.month &&
              dt.day == tanggalAcuan.day;
        case PeriodeLaporan.minggu:
          final awalMinggu = DateTime(
            tanggalAcuan.year,
            tanggalAcuan.month,
            tanggalAcuan.day,
          ).subtract(Duration(days: tanggalAcuan.weekday - 1));
          final akhirMinggu = awalMinggu.add(const Duration(days: 7));
          return !dt.isBefore(awalMinggu) && dt.isBefore(akhirMinggu);
        case PeriodeLaporan.bulan:
          return dt.year == tanggalAcuan.year && dt.month == tanggalAcuan.month;
        case PeriodeLaporan.tahun:
          return dt.year == tanggalAcuan.year;
      }
    }).toList();

    int totalOmzet = 0;
    int jumlahTrxValid = 0;
    int omzetTunai = 0;
    int omzetQris = 0;
    int trxTunai = 0;
    int trxQris = 0;

    final petaProduk = <String, ({int qty, int omzet})>{};
    final petaGrafik = <String, ({int omset, int trx, int item})>{};

    // Siapkan sumbu grafik agar rapi meski omset 0
    if (periode == PeriodeLaporan.hari) {
      for (final blok in ['00-06', '06-12', '12-18', '18-24']) {
        petaGrafik[blok] = (omset: 0, trx: 0, item: 0);
      }
    } else if (periode == PeriodeLaporan.minggu) {
      for (final h in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']) {
        petaGrafik[h] = (omset: 0, trx: 0, item: 0);
      }
    } else if (periode == PeriodeLaporan.bulan) {
      for (final m in ['M1', 'M2', 'M3', 'M4', 'M5']) {
        petaGrafik[m] = (omset: 0, trx: 0, item: 0);
      }
    } else {
      for (final b in [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
      ]) {
        petaGrafik[b] = (omset: 0, trx: 0, item: 0);
      }
    }

    for (final trx in tersaring) {
      if (trx.apakahVoid) continue;
      jumlahTrxValid++;
      totalOmzet += trx.totalBayar;

      if (trx.metodeBayar == 'qris') {
        omzetQris += trx.totalBayar;
        trxQris++;
      } else {
        omzetTunai += trx.totalBayar;
        trxTunai++;
      }

      int itemTrxIni = 0;
      for (final item in trx.daftarItem) {
        itemTrxIni += item.jumlah;
        final lama = petaProduk[item.namaProduk];
        petaProduk[item.namaProduk] = (
          qty: (lama?.qty ?? 0) + item.jumlah,
          omzet: (lama?.omzet ?? 0) + item.subtotal,
        );
      }

      final dt = DateTime.tryParse(trx.dibuatPada)?.toLocal();
      if (dt != null) {
        late String kunci;
        switch (periode) {
          case PeriodeLaporan.hari:
            if (dt.hour < 6) {
              kunci = '00-06';
            } else if (dt.hour < 12) {
              kunci = '06-12';
            } else if (dt.hour < 18) {
              kunci = '12-18';
            } else {
              kunci = '18-24';
            }
          case PeriodeLaporan.minggu:
            const hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
            kunci = hari[(dt.weekday - 1).clamp(0, 6)];
          case PeriodeLaporan.bulan:
            final mingguKe = ((dt.day - 1) ~/ 7) + 1;
            kunci = 'M${mingguKe.clamp(1, 5)}';
          case PeriodeLaporan.tahun:
            const bulan = [
              'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
              'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
            ];
            kunci = bulan[(dt.month - 1).clamp(0, 11)];
        }
        final prev = petaGrafik[kunci] ?? (omset: 0, trx: 0, item: 0);
        petaGrafik[kunci] = (
          omset: prev.omset + trx.totalBayar,
          trx: prev.trx + 1,
          item: prev.item + itemTrxIni,
        );
      }
    }

    final terlaris = petaProduk.entries
        .map(
          (e) => ProdukTerlaris(
            namaProduk: e.key,
            jumlahTerjual: e.value.qty,
            totalOmzet: e.value.omzet,
          ),
        )
        .toList()
      ..sort((a, b) => b.jumlahTerjual.compareTo(a.jumlahTerjual));

    return RingkasanLaporan(
      totalOmzet: totalOmzet,
      jumlahTransaksi: jumlahTrxValid,
      omzetTunai: omzetTunai,
      omzetQris: omzetQris,
      transaksiTunai: trxTunai,
      transaksiQris: trxQris,
      titikGrafik: petaGrafik.entries
          .map(
            (e) => TitikGrafik(
              label: e.key,
              nilai: e.value.omset,
              jumlahTransaksi: e.value.trx,
              jumlahItem: e.value.item,
            ),
          )
          .toList(),
      produkTerlaris: terlaris.take(8).toList(),
      daftarTransaksi: tersaring,
    );
  }
}
