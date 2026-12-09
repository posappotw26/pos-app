import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database_lokal.dart';
import '../model/model_brand.dart';
import '../model/model_diskon.dart';
import '../model/model_karyawan.dart';
import '../model/model_pengaturan.dart';
import '../model/model_produk.dart';
import '../model/model_transaksi.dart';
import '../model/profil_owner.dart';
import 'layanan_toko.dart';
import 'util_keamanan.dart';

enum StatusSyncStaff {
  berhasil,
  offline,
  kodeBerubah,
  cabangDihapus,
  logoutPaksa,
  gagal,
}

class HasilSyncStaff {
  const HasilSyncStaff({
    required this.status,
    this.pesan,
    this.waktuKodeDiubah,
  });

  final StatusSyncStaff status;
  final String? pesan;
  final DateTime? waktuKodeDiubah;
}

/// Layanan sinkronisasi dua arah Offline-First antara SQLite dan Supabase.
class LayananSync {
  LayananSync._();

  static final LayananSync instansi = LayananSync._();
  final DatabaseLokal _lokal = DatabaseLokal.instansi;

  SupabaseClient get _supabase => Supabase.instance.client;

  /// Menjalankan sinkronisasi penuh sisi Owner (push antrean + pull data terbaru).
  Future<({bool sukses, String pesan})> sinkronkanSemuaOwner() async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return (
        sukses: false,
        pesan: 'Perangkat sedang offline. Data tetap aman di perangkat lokal.',
      );
    }

    final user = _supabase.auth.currentUser;
    if (user == null) {
      return (
        sukses: false,
        pesan: 'Sesi server berakhir. Verifikasi ulang via Google jika perlu.',
      );
    }

    try {
      // 1. Kirim seluruh antrean sinkronisasi lokal secara berurutan
      final antrean = await _lokal.ambilDaftarAntreanMenunggu();
      for (final item in antrean) {
        final idAntrean = item['id'] as int;
        final tabel = item['tabel_tujuan'] as String;
        final aksi = item['aksi'] as String;
        final dataId = item['data_id'] as String;
        final payload =
            jsonDecode(item['payload_json'] as String) as Map<String, dynamic>;

        if (aksi == 'upsert') {
          await _supabase.from(tabel).upsert(payload);
        } else if (aksi == 'update') {
          final kolomKunci =
              (tabel == 'pengaturan_bayar' || tabel == 'pengaturan_struk')
                  ? 'cabang_id'
                  : 'id';
          await _supabase.from(tabel).update(payload).eq(kolomKunci, dataId);
        } else if (aksi == 'delete') {
          await _supabase.from(tabel).delete().eq('id', dataId);
        }
        await _lokal.hapusAntreanById(idAntrean);
      }

      // 2. Tarik data terbaru milik Owner dari Supabase
      final ownerId = user.id;

      final profilRemote = await _supabase
          .from('profil_owner')
          .select()
          .eq('id', ownerId)
          .maybeSingle();
      if (profilRemote != null) {
        await _lokal.simpanProfilOwner(ProfilOwner.dariMap(profilRemote));
      }

      await _tarikTabelOwner(ownerId);

      await _lokal.simpanNilaiSesi(
        'terakhir_sync',
        DateTime.now().toIso8601String(),
      );
      LayananToko.instansi.beritahuPerubahan();
      return (sukses: true, pesan: 'Sinkronisasi berhasil.');
    } catch (e) {
      return (sukses: false, pesan: 'Sinkronisasi tertunda: $e');
    }
  }

  Future<void> _tarikTabelOwner(String ownerId) async {
    try {
      final brands =
          await _supabase.from('brand').select().eq('owner_id', ownerId);
      for (final row in brands) {
        await _lokal.simpanBrand(
          Brand.dariMap({...row, 'sudah_tersinkron': true}),
        );
      }
    } catch (_) {}

    try {
      final cabangs =
          await _supabase.from('cabang').select().eq('owner_id', ownerId);
      for (final row in cabangs) {
        await _lokal.simpanCabang(
          Cabang.dariMap({...row, 'sudah_tersinkron': true}),
        );
      }
    } catch (_) {}

    try {
      final produks =
          await _supabase.from('produk').select().eq('owner_id', ownerId);
      for (final row in produks) {
        await _lokal.simpanProduk(Produk.dariMap(row));
      }
    } catch (_) {}

    try {
      final karyawans =
          await _supabase.from('karyawan').select().eq('owner_id', ownerId);
      for (final row in karyawans) {
        await _lokal.simpanKaryawan(Karyawan.dariMap(row));
      }
    } catch (_) {}

    try {
      final diskons =
          await _supabase.from('diskon').select().eq('owner_id', ownerId);
      for (final row in diskons) {
        await _lokal.simpanDiskon(Diskon.dariMap(row));
      }
    } catch (_) {}

    try {
      final bayars = await _supabase
          .from('pengaturan_bayar')
          .select()
          .eq('owner_id', ownerId);
      for (final row in bayars) {
        await _lokal.simpanPengaturanBayar(PengaturanBayar.dariMap(row));
      }
    } catch (_) {}

    try {
      final struks = await _supabase
          .from('pengaturan_struk')
          .select()
          .eq('owner_id', ownerId);
      for (final row in struks) {
        await _lokal.simpanPengaturanStruk(PengaturanStruk.dariMap(row));
      }
    } catch (_) {}

    try {
      final trxs = await _supabase
          .from('transaksi')
          .select()
          .eq('owner_id', ownerId)
          .order('dibuat_pada', ascending: false)
          .limit(300);
      for (final row in trxs) {
        await _lokal.simpanTransaksi(
          Transaksi.dariMap({...row, 'sudah_tersinkron': true}),
        );
      }
    } catch (_) {}

    try {
      final lokalNotifs = await _lokal.ambilNotifikasi(peran: 'owner');
      final idSudahDibacaLokal = lokalNotifs
          .where((n) => n.sudahDibaca)
          .map((n) => n.id)
          .toSet();

      final notifs = await _supabase
          .from('notifikasi')
          .select()
          .eq('owner_id', ownerId)
          .order('dibuat_pada', ascending: false)
          .limit(100);
      for (final row in notifs) {
        final item = NotifikasiApp.dariMap(row);
        final sudahDibacaFinal =
            item.sudahDibaca || idSudahDibacaLokal.contains(item.id);
        await _lokal.simpanNotifikasi(
          NotifikasiApp(
            id: item.id,
            ownerId: item.ownerId,
            brandId: item.brandId,
            cabangId: item.cabangId,
            targetPeran: item.targetPeran,
            judul: item.judul,
            pesan: item.pesan,
            tipe: item.tipe,
            sudahDibaca: sudahDibacaFinal,
            dibuatPada: item.dibuatPada,
          ),
        );
      }
    } catch (_) {}
  }

  /// Sinkronisasi sisi Staff menggunakan RPC berbasis Kode Cabang.
  /// Juga mendeteksi jika cabang dihapus, logout paksa, atau kode cabang diubah (jeda 10 menit).
  Future<HasilSyncStaff> sinkronkanStaff({
    required String cabangId,
    required String kodeLokal,
    required String perangkatId,
  }) async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return const HasilSyncStaff(
        status: StatusSyncStaff.offline,
        pesan: 'Mode offline aktif. Data transaksi tersimpan lokal.',
      );
    }

    try {
      // Kirim antrean transaksi & status produk milik Staff lewat RPC
      final antrean = await _lokal.ambilDaftarAntreanMenunggu();
      for (final item in antrean) {
        final idAntrean = item['id'] as int;
        final tabel = item['tabel_tujuan'] as String;
        final payload =
            jsonDecode(item['payload_json'] as String) as Map<String, dynamic>;

        if (tabel == 'transaksi') {
          await _supabase.rpc(
            'staff_simpan_transaksi',
            params: {
              'p_cabang_id': cabangId,
              'p_kode': kodeLokal,
              'p_payload': payload,
            },
          );
          await _lokal.hapusAntreanById(idAntrean);
        } else if (tabel == 'produk') {
          await _supabase.rpc(
            'staff_ubah_ketersediaan_produk',
            params: {
              'p_cabang_id': cabangId,
              'p_kode': kodeLokal,
              'p_produk_id': item['data_id'],
              'p_tersedia': payload['tersedia'] == true,
            },
          );
          await _lokal.hapusAntreanById(idAntrean);
        }
      }

      // Cek status cabang terbaru dari server
      final respon = await _supabase.rpc(
        'staff_cek_status_cabang',
        params: {
          'p_cabang_id': cabangId,
          'p_perangkat_id': perangkatId,
        },
      );

      if (respon is Map<String, dynamic>) {
        final statusCabang = (respon['status'] ?? 'aktif').toString();
        if (statusCabang == 'dihapus') {
          return const HasilSyncStaff(
            status: StatusSyncStaff.cabangDihapus,
            pesan: 'Cabang ini sudah tidak aktif / dihapus oleh Owner.',
          );
        }
        if (respon['logout_paksa'] == true) {
          return const HasilSyncStaff(
            status: StatusSyncStaff.logoutPaksa,
            pesan: 'Perangkat ini telah dikeluarkan (Logout Paksa) oleh Owner.',
          );
        }

        final kodeRemote = (respon['kode_cabang'] ?? '').toString();
        if (kodeRemote.isNotEmpty &&
            kodeRemote.toUpperCase() != kodeLokal.toUpperCase()) {
          final waktuUbah =
              DateTime.tryParse((respon['kode_diubah_pada'] ?? '').toString()) ??
                  DateTime.now();
          return HasilSyncStaff(
            status: StatusSyncStaff.kodeBerubah,
            waktuKodeDiubah: waktuUbah,
            pesan:
                'Kode Cabang diubah oleh Owner. Anda memiliki jeda 10 menit untuk menyelesaikan transaksi sebelum logout otomatis.',
          );
        }

        // Perbarui cache data cabang terbaru
        await _simpanPaketDataStaff(respon);
      }

      await _lokal.simpanNilaiSesi(
        'terakhir_sync',
        DateTime.now().toIso8601String(),
      );
      LayananToko.instansi.beritahuPerubahan();
      return const HasilSyncStaff(
        status: StatusSyncStaff.berhasil,
        pesan: 'Data cabang berhasil disinkronkan.',
      );
    } catch (e) {
      return HasilSyncStaff(
        status: StatusSyncStaff.gagal,
        pesan: 'Sinkronisasi belum tersambung: $e',
      );
    }
  }

  Future<void> _simpanPaketDataStaff(Map<String, dynamic> paket) async {
    if (paket['brand'] is Map) {
      await _lokal.simpanBrand(
        Brand.dariMap({
          ...Map<String, dynamic>.from(paket['brand'] as Map),
          'sudah_tersinkron': true,
        }),
      );
    }
    if (paket['cabang'] is Map) {
      await _lokal.simpanCabang(
        Cabang.dariMap({
          ...Map<String, dynamic>.from(paket['cabang'] as Map),
          'sudah_tersinkron': true,
        }),
      );
    }
    if (paket['owner_id'] is String) {
      await _lokal.simpanNilaiSesi(
        'staff_owner_id',
        paket['owner_id'] as String,
      );
    }
    if (paket['produk'] is List) {
      for (final p in paket['produk'] as List) {
        await _lokal.simpanProduk(
          Produk.dariMap(Map<String, dynamic>.from(p as Map)),
        );
      }
    }
    if (paket['karyawan'] is List) {
      for (final k in paket['karyawan'] as List) {
        await _lokal.simpanKaryawan(
          Karyawan.dariMap(Map<String, dynamic>.from(k as Map)),
        );
      }
    }
    if (paket['diskon'] is List) {
      for (final d in paket['diskon'] as List) {
        await _lokal.simpanDiskon(
          Diskon.dariMap(Map<String, dynamic>.from(d as Map)),
        );
      }
    }
    if (paket['pengaturan_bayar'] is Map) {
      await _lokal.simpanPengaturanBayar(
        PengaturanBayar.dariMap(
          Map<String, dynamic>.from(paket['pengaturan_bayar'] as Map),
        ),
      );
    }
    if (paket['pengaturan_struk'] is Map) {
      await _lokal.simpanPengaturanStruk(
        PengaturanStruk.dariMap(
          Map<String, dynamic>.from(paket['pengaturan_struk'] as Map),
        ),
      );
    }
  }
}
