import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../model/model_brand.dart';
import '../model/model_diskon.dart';
import '../model/model_karyawan.dart';
import '../model/model_pengaturan.dart';
import '../model/model_produk.dart';
import '../model/model_transaksi.dart';
import '../model/profil_owner.dart';
import '../model/status_cooldown.dart';

/// Pengelola database SQLite lokal untuk arsitektur Offline-First penuh.
class DatabaseLokal {
  DatabaseLokal._();

  static final DatabaseLokal instansi = DatabaseLokal._();
  static const String _namaDatabase = 'pos_app_lokal.db';
  static const int _versiDatabase = 3;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _bukaDatabase();
    return _db!;
  }

  Future<Database> _bukaDatabase() async {
    final direktoriDb = await getDatabasesPath();
    final lokasi = p.join(direktoriDb, _namaDatabase);

    return openDatabase(
      lokasi,
      version: _versiDatabase,
      onCreate: (db, versi) async {
        await _buatTabelDasar(db);
        await _buatTabelOperasional(db);
      },
      onUpgrade: (db, versiLama, versiBaru) async {
        if (versiLama < 2) {
          await _buatTabelOperasional(db);
        }
        if (versiLama < 3) {
          try {
            await db.execute(
              'ALTER TABLE diskon ADD COLUMN maksimal_potongan INTEGER NOT NULL DEFAULT 0',
            );
          } catch (_) {}
        }
      },
    );
  }

  Future<void> _buatTabelDasar(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profil_owner (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL,
        nama TEXT NOT NULL,
        foto_url TEXT,
        pin_hash TEXT,
        dibuat_pada TEXT NOT NULL,
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sesi_lokal (
        kunci TEXT PRIMARY KEY,
        nilai TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS status_keamanan (
        kunci TEXT PRIMARY KEY,
        jumlah_gagal INTEGER NOT NULL DEFAULT 0,
        waktu_selesai_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS antrean_sync (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tabel_tujuan TEXT NOT NULL,
        aksi TEXT NOT NULL,
        data_id TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        dibuat_pada TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'menunggu'
      )
    ''');
  }

  Future<void> _buatTabelOperasional(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS brand (
        id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'aktif',
        sudah_tersinkron INTEGER NOT NULL DEFAULT 0,
        dibuat_pada TEXT NOT NULL,
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cabang (
        id TEXT PRIMARY KEY,
        brand_id TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        nama TEXT NOT NULL,
        alamat TEXT NOT NULL,
        telepon TEXT NOT NULL DEFAULT '',
        kode_cabang TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'aktif',
        jumlah_perangkat_aktif INTEGER NOT NULL DEFAULT 0,
        sudah_tersinkron INTEGER NOT NULL DEFAULT 0,
        kode_diubah_pada TEXT,
        dibuat_pada TEXT NOT NULL,
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS produk (
        id TEXT PRIMARY KEY,
        brand_id TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL,
        harga_dasar INTEGER NOT NULL,
        deskripsi TEXT NOT NULL DEFAULT '',
        foto_base64 TEXT,
        tersedia INTEGER NOT NULL DEFAULT 1,
        status TEXT NOT NULL DEFAULT 'aktif',
        varian_json TEXT NOT NULL DEFAULT '[]',
        cabang_ids_json TEXT NOT NULL DEFAULT '[]',
        dibuat_pada TEXT NOT NULL,
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS karyawan (
        id TEXT PRIMARY KEY,
        cabang_id TEXT NOT NULL,
        brand_id TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        nama TEXT NOT NULL,
        email TEXT NOT NULL DEFAULT '',
        pin_hash TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'aktif',
        dibuat_pada TEXT NOT NULL,
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS diskon (
        id TEXT PRIMARY KEY,
        brand_id TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        nama TEXT NOT NULL,
        tipe TEXT NOT NULL,
        nilai INTEGER NOT NULL,
        minimal_belanja INTEGER NOT NULL DEFAULT 0,
        maksimal_potongan INTEGER NOT NULL DEFAULT 0,
        aktif INTEGER NOT NULL DEFAULT 1,
        status TEXT NOT NULL DEFAULT 'aktif',
        cabang_ids_json TEXT NOT NULL DEFAULT '[]',
        dibuat_pada TEXT NOT NULL,
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pengaturan_bayar (
        cabang_id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        tunai_aktif INTEGER NOT NULL DEFAULT 1,
        qris_aktif INTEGER NOT NULL DEFAULT 0,
        qris_statis_payload TEXT NOT NULL DEFAULT '',
        nama_merchant_qris TEXT NOT NULL DEFAULT '',
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pengaturan_struk (
        cabang_id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        ukuran_kertas TEXT NOT NULL DEFAULT '58mm',
        auto_print INTEGER NOT NULL DEFAULT 0,
        tampil_logo INTEGER NOT NULL DEFAULT 0,
        tampil_alamat INTEGER NOT NULL DEFAULT 1,
        tampil_telepon INTEGER NOT NULL DEFAULT 1,
        tampil_nama_kasir INTEGER NOT NULL DEFAULT 1,
        tampil_footer INTEGER NOT NULL DEFAULT 1,
        pesan_footer TEXT NOT NULL DEFAULT 'Terima kasih telah berbelanja!',
        nama_printer_terakhir TEXT NOT NULL DEFAULT '',
        diperbarui_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaksi (
        id TEXT PRIMARY KEY,
        nomor_struk TEXT NOT NULL,
        brand_id TEXT NOT NULL,
        cabang_id TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        shift_id TEXT,
        nama_kasir TEXT NOT NULL,
        peran_kasir TEXT NOT NULL,
        items_json TEXT NOT NULL,
        subtotal INTEGER NOT NULL,
        nama_diskon TEXT,
        potongan_diskon INTEGER NOT NULL DEFAULT 0,
        total_bayar INTEGER NOT NULL,
        metode_bayar TEXT NOT NULL,
        uang_diterima INTEGER NOT NULL,
        kembalian INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'selesai',
        alasan_void TEXT,
        sudah_tersinkron INTEGER NOT NULL DEFAULT 0,
        dibuat_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pesanan_pending (
        id TEXT PRIMARY KEY,
        cabang_id TEXT NOT NULL,
        label TEXT NOT NULL,
        items_json TEXT NOT NULL,
        diskon_id TEXT,
        dibuat_pada TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS shift_kasir (
        id TEXT PRIMARY KEY,
        cabang_id TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        karyawan_id TEXT,
        nama_kasir TEXT NOT NULL,
        peran TEXT NOT NULL,
        waktu_mulai TEXT NOT NULL,
        waktu_selesai TEXT,
        status TEXT NOT NULL DEFAULT 'aktif'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS notifikasi (
        id TEXT PRIMARY KEY,
        owner_id TEXT NOT NULL,
        brand_id TEXT,
        cabang_id TEXT,
        target_peran TEXT NOT NULL,
        judul TEXT NOT NULL,
        pesan TEXT NOT NULL,
        tipe TEXT NOT NULL DEFAULT 'info',
        sudah_dibaca INTEGER NOT NULL DEFAULT 0,
        dibuat_pada TEXT NOT NULL
      )
    ''');
  }

  // =========================================================
  // PROFIL OWNER
  // =========================================================

  Future<void> simpanProfilOwner(ProfilOwner profil) async {
    final db = await database;
    await db.insert(
      'profil_owner',
      profil.keMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ProfilOwner?> ambilProfilOwner() async {
    final db = await database;
    final hasil = await db.query('profil_owner', limit: 1);
    if (hasil.isEmpty) return null;
    return ProfilOwner.dariMap(hasil.first);
  }

  // =========================================================
  // SESI & PENGATURAN LOKAL
  // =========================================================

  Future<void> simpanNilaiSesi(String kunci, String? nilai) async {
    final db = await database;
    if (nilai == null) {
      await db.delete('sesi_lokal', where: 'kunci = ?', whereArgs: [kunci]);
      return;
    }
    await db.insert(
      'sesi_lokal',
      {'kunci': kunci, 'nilai': nilai},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> ambilNilaiSesi(String kunci) async {
    final db = await database;
    final hasil = await db.query(
      'sesi_lokal',
      where: 'kunci = ?',
      whereArgs: [kunci],
      limit: 1,
    );
    if (hasil.isEmpty) return null;
    return hasil.first['nilai'] as String?;
  }

  Future<bool> apakahSesiAktif() async {
    final nilai = await ambilNilaiSesi('sesi_aktif');
    return nilai == '1';
  }

  Future<void> aturSesiAktif(bool aktif, {String? peran}) async {
    await simpanNilaiSesi('sesi_aktif', aktif ? '1' : '0');
    if (peran != null) {
      await simpanNilaiSesi('peran_aktif', peran);
    }
  }

  // =========================================================
  // STATUS KEAMANAN (COOLDOWN PIN)
  // =========================================================

  Future<StatusCooldown> ambilStatusCooldown(String kunci) async {
    final db = await database;
    final hasil = await db.query(
      'status_keamanan',
      where: 'kunci = ?',
      whereArgs: [kunci],
      limit: 1,
    );
    if (hasil.isEmpty) return StatusCooldown.kosong;
    return StatusCooldown.dariMap(hasil.first);
  }

  Future<void> simpanStatusCooldown(String kunci, StatusCooldown status) async {
    final db = await database;
    await db.insert(
      'status_keamanan',
      status.keMap(kunci),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> resetStatusCooldown(String kunci) async {
    final db = await database;
    await db.delete(
      'status_keamanan',
      where: 'kunci = ?',
      whereArgs: [kunci],
    );
  }

  // =========================================================
  // ANTREAN SINKRONISASI (OFFLINE-FIRST)
  // =========================================================

  Future<void> tambahAntreanSync({
    required String tabelTujuan,
    required String aksi,
    required String dataId,
    required Map<String, dynamic> payload,
  }) async {
    final db = await database;
    await db.insert('antrean_sync', {
      'tabel_tujuan': tabelTujuan,
      'aksi': aksi,
      'data_id': dataId,
      'payload_json': jsonEncode(payload),
      'dibuat_pada': DateTime.now().toIso8601String(),
      'status': 'menunggu',
    });
  }

  Future<int> hitungAntreanBelumTerkirim() async {
    final db = await database;
    final hasil = await db.rawQuery(
      "SELECT COUNT(*) AS total FROM antrean_sync WHERE status = 'menunggu'",
    );
    return Sqflite.firstIntValue(hasil) ?? 0;
  }

  Future<List<Map<String, dynamic>>> ambilDaftarAntreanMenunggu() async {
    final db = await database;
    return db.query(
      'antrean_sync',
      where: "status = 'menunggu'",
      orderBy: 'id ASC',
    );
  }

  Future<void> hapusAntreanById(int id) async {
    final db = await database;
    await db.delete('antrean_sync', where: 'id = ?', whereArgs: [id]);
  }

  // =========================================================
  // BRAND & CABANG
  // =========================================================

  Future<void> simpanBrand(Brand brand) async {
    final db = await database;
    await db.insert(
      'brand',
      brand.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Brand>> ambilSemuaBrandAktif() async {
    final db = await database;
    final rows = await db.query(
      'brand',
      where: "status = 'aktif'",
      orderBy: 'dibuat_pada ASC',
    );
    return rows.map(Brand.dariMap).toList();
  }

  Future<void> simpanCabang(Cabang cabang) async {
    final db = await database;
    await db.insert(
      'cabang',
      cabang.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Cabang>> ambilCabangAktif({String? brandId}) async {
    final db = await database;
    final rows = brandId == null
        ? await db.query(
            'cabang',
            where: "status != 'dihapus'",
            orderBy: 'dibuat_pada ASC',
          )
        : await db.query(
            'cabang',
            where: "brand_id = ? AND status != 'dihapus'",
            whereArgs: [brandId],
            orderBy: 'dibuat_pada ASC',
          );
    return rows.map(Cabang.dariMap).toList();
  }

  Future<Cabang?> ambilCabangById(String cabangId) async {
    final db = await database;
    final rows = await db.query(
      'cabang',
      where: 'id = ?',
      whereArgs: [cabangId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Cabang.dariMap(rows.first);
  }

  Future<Cabang?> ambilCabangByKode(String kode) async {
    final db = await database;
    final rows = await db.query(
      'cabang',
      where: "UPPER(kode_cabang) = ? AND status != 'dihapus'",
      whereArgs: [kode.trim().toUpperCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Cabang.dariMap(rows.first);
  }

  // =========================================================
  // PRODUK
  // =========================================================

  Future<void> simpanProduk(Produk produk) async {
    final db = await database;
    await db.insert(
      'produk',
      produk.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Produk>> ambilProdukBrand(String brandId) async {
    final db = await database;
    final rows = await db.query(
      'produk',
      where:
          "TRIM(brand_id) = ? AND COALESCE(LOWER(status), 'aktif') != 'dihapus'",
      whereArgs: [brandId.trim()],
      orderBy: 'nama ASC',
    );
    return rows.map(Produk.dariMap).toList();
  }

  // =========================================================
  // KARYAWAN
  // =========================================================

  Future<void> simpanKaryawan(Karyawan karyawan) async {
    final db = await database;
    await db.insert(
      'karyawan',
      karyawan.keMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Karyawan>> ambilKaryawanCabang(String cabangId) async {
    final db = await database;
    final rows = await db.query(
      'karyawan',
      where: "cabang_id = ? AND status != 'dihapus'",
      whereArgs: [cabangId],
      orderBy: 'status ASC, nama ASC',
    );
    return rows.map(Karyawan.dariMap).toList();
  }

  // =========================================================
  // DISKON
  // =========================================================

  Future<void> simpanDiskon(Diskon diskon) async {
    final db = await database;
    await db.insert(
      'diskon',
      diskon.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Diskon>> ambilDiskonBrand(String brandId) async {
    final db = await database;
    final rows = await db.query(
      'diskon',
      where: "brand_id = ? AND status = 'aktif'",
      whereArgs: [brandId],
      orderBy: 'dibuat_pada DESC',
    );
    return rows.map(Diskon.dariMap).toList();
  }

  // =========================================================
  // PENGATURAN BAYAR & STRUK
  // =========================================================

  Future<void> simpanPengaturanBayar(PengaturanBayar pengaturan) async {
    final db = await database;
    await db.insert(
      'pengaturan_bayar',
      pengaturan.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PengaturanBayar?> ambilPengaturanBayar(String cabangId) async {
    final db = await database;
    final rows = await db.query(
      'pengaturan_bayar',
      where: 'cabang_id = ?',
      whereArgs: [cabangId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PengaturanBayar.dariMap(rows.first);
  }

  Future<void> simpanPengaturanStruk(PengaturanStruk pengaturan) async {
    final db = await database;
    await db.insert(
      'pengaturan_struk',
      pengaturan.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PengaturanStruk?> ambilPengaturanStruk(String cabangId) async {
    final db = await database;
    final rows = await db.query(
      'pengaturan_struk',
      where: 'cabang_id = ?',
      whereArgs: [cabangId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PengaturanStruk.dariMap(rows.first);
  }

  // =========================================================
  // TRANSAKSI, PENDING, SHIFT, & NOTIFIKASI
  // =========================================================

  Future<void> simpanTransaksi(Transaksi trx) async {
    final db = await database;
    await db.insert(
      'transaksi',
      trx.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Transaksi>> ambilTransaksi({
    String? brandId,
    String? cabangId,
  }) async {
    final db = await database;
    String? where;
    List<Object?>? args;
    if (cabangId != null) {
      where = 'cabang_id = ?';
      args = [cabangId];
    } else if (brandId != null) {
      where = 'brand_id = ?';
      args = [brandId];
    }
    final rows = await db.query(
      'transaksi',
      where: where,
      whereArgs: args,
      orderBy: 'dibuat_pada DESC',
    );
    return rows.map(Transaksi.dariMap).toList();
  }

  Future<void> simpanPesananPending(PesananPending pending) async {
    final db = await database;
    await db.insert(
      'pesanan_pending',
      pending.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PesananPending>> ambilPesananPending(String cabangId) async {
    final db = await database;
    final rows = await db.query(
      'pesanan_pending',
      where: 'cabang_id = ?',
      whereArgs: [cabangId],
      orderBy: 'dibuat_pada DESC',
    );
    return rows.map(PesananPending.dariMap).toList();
  }

  Future<void> hapusPesananPending(String id) async {
    final db = await database;
    await db.delete('pesanan_pending', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> simpanShift(ShiftKasir shift) async {
    final db = await database;
    await db.insert(
      'shift_kasir',
      shift.keMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ShiftKasir?> ambilShiftAktif(String cabangId) async {
    final db = await database;
    final rows = await db.query(
      'shift_kasir',
      where: "cabang_id = ? AND status = 'aktif'",
      whereArgs: [cabangId],
      orderBy: 'waktu_mulai DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ShiftKasir.dariMap(rows.first);
  }

  Future<void> simpanNotifikasi(NotifikasiApp notif) async {
    final db = await database;
    await db.insert(
      'notifikasi',
      notif.keMapLokal(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<NotifikasiApp>> ambilNotifikasi({
    required String peran,
    String? brandId,
    String? cabangId,
  }) async {
    final db = await database;
    final kondisi = <String>["(target_peran = ? OR target_peran = 'semua')"];
    final argumen = <Object?>[peran];

    if (brandId != null && brandId.isNotEmpty) {
      kondisi.add('brand_id = ?');
      argumen.add(brandId);
    }
    if (cabangId != null && cabangId.isNotEmpty) {
      kondisi.add('cabang_id = ?');
      argumen.add(cabangId);
    }

    final rows = await db.query(
      'notifikasi',
      where: kondisi.join(' AND '),
      whereArgs: argumen,
      orderBy: 'dibuat_pada DESC',
      limit: 100,
    );
    return rows.map(NotifikasiApp.dariMap).toList();
  }

  Future<void> tandaiSemuaNotifikasiDibaca(String peran) async {
    final db = await database;
    await db.update(
      'notifikasi',
      {'sudah_dibaca': 1},
      where: "target_peran = ? OR target_peran = 'semua'",
      whereArgs: [peran],
    );
  }

  Future<void> hapusNotifikasiBerdasarkanIds(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(', ');
    await db.delete(
      'notifikasi',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  // =========================================================
  // BERSIHKAN DATA SAAT GANTI AKUN / LOGOUT STAFF
  // =========================================================

  Future<void> bersihkanDataAkun({bool simpanJejakCabang = false}) async {
    final db = await database;
    final temaTersimpan = await ambilNilaiSesi('tema_aplikasi');
    final jejakCabangId =
        simpanJejakCabang ? await ambilNilaiSesi('id_cabang_terakhir') : null;
    final jejakNamaCabang =
        simpanJejakCabang ? await ambilNilaiSesi('nama_cabang_terakhir') : null;
    final jejakOwnerId =
        simpanJejakCabang ? await ambilNilaiSesi('owner_cabang_terakhir') : null;
    final jejakKodeCabang =
        simpanJejakCabang ? await ambilNilaiSesi('kode_cabang_terakhir') : null;

    await db.transaction((txn) async {
      await txn.delete('profil_owner');
      await txn.delete('sesi_lokal');
      await txn.delete('status_keamanan');
      await txn.delete('antrean_sync');
      await txn.delete('brand');
      await txn.delete('cabang');
      await txn.delete('produk');
      await txn.delete('karyawan');
      await txn.delete('diskon');
      await txn.delete('pengaturan_bayar');
      await txn.delete('pengaturan_struk');
      await txn.delete('transaksi');
      await txn.delete('pesanan_pending');
      await txn.delete('shift_kasir');
      await txn.delete('notifikasi');

      if (temaTersimpan != null) {
        await txn.insert('sesi_lokal', {
          'kunci': 'tema_aplikasi',
          'nilai': temaTersimpan,
        });
      }
      if (jejakCabangId != null) {
        await txn.insert('sesi_lokal', {
          'kunci': 'id_cabang_terakhir',
          'nilai': jejakCabangId,
        });
      }
      if (jejakNamaCabang != null) {
        await txn.insert('sesi_lokal', {
          'kunci': 'nama_cabang_terakhir',
          'nilai': jejakNamaCabang,
        });
      }
      if (jejakOwnerId != null) {
        await txn.insert('sesi_lokal', {
          'kunci': 'owner_cabang_terakhir',
          'nilai': jejakOwnerId,
        });
      }
      if (jejakKodeCabang != null) {
        await txn.insert('sesi_lokal', {
          'kunci': 'kode_cabang_terakhir',
          'nilai': jejakKodeCabang,
        });
      }
    });
  }
}
