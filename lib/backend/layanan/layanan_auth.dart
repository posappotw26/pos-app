import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/config_aplikasi.dart';
import '../data/database_lokal.dart';
import '../model/model_brand.dart';
import '../model/model_diskon.dart';
import '../model/model_karyawan.dart';
import '../model/model_pengaturan.dart';
import '../model/model_produk.dart';
import '../model/profil_owner.dart';
import '../model/status_cooldown.dart';
import 'layanan_sync.dart';
import 'util_keamanan.dart';

enum TipeHasilAuth {
  suksesDashboard,
  perluBuatPin,
  dibatalkan,
  butuhSyncDulu,
  gagal,
}

class HasilAuth {
  const HasilAuth({
    required this.tipe,
    this.pesan,
    this.profil,
    this.cooldown,
    this.brandStaff,
    this.cabangStaff,
  });

  final TipeHasilAuth tipe;
  final String? pesan;
  final ProfilOwner? profil;
  final StatusCooldown? cooldown;
  final Brand? brandStaff;
  final Cabang? cabangStaff;
}

class HasilVerifikasiShift {
  const HasilVerifikasiShift({
    required this.berhasil,
    this.karyawan,
    this.pesan = '',
  });

  final bool berhasil;
  final Karyawan? karyawan;
  final String pesan;
}

class StatusAwalAplikasi {
  const StatusAwalAplikasi({
    required this.sesiAktif,
    this.peranAktif,
    this.profilOwner,
    this.brandStaff,
    this.cabangStaff,
  });

  final bool sesiAktif;
  final String? peranAktif;
  final ProfilOwner? profilOwner;
  final Brand? brandStaff;
  final Cabang? cabangStaff;
}

/// Layanan autentikasi Owner (Google Sign-In Native + PIN) dan Staff (Kode Cabang + PIN Shift 4 digit).
class LayananAuth {
  LayananAuth._();

  static final LayananAuth instansi = LayananAuth._();
  static const String kunciCooldownOwner = 'pin_owner';

  final DatabaseLokal _lokal = DatabaseLokal.instansi;
  bool _googleSudahInisialisasi = false;

  SupabaseClient get _supabase => Supabase.instance.client;

  Future<void> _pastikanGoogleSiap() async {
    if (_googleSudahInisialisasi) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: ConfigAplikasi.googleWebClientId,
    );
    _googleSudahInisialisasi = true;
  }

  /// Memeriksa status sesi dan data SQLite saat aplikasi pertama kali dibuka.
  Future<StatusAwalAplikasi> cekStatusAwal() async {
    final sesiAktif = await _lokal.apakahSesiAktif();
    final peran = await _lokal.ambilNilaiSesi('peran_aktif');

    if (sesiAktif && peran == 'staff') {
      final cabangId = await _lokal.ambilNilaiSesi('staff_cabang_id');
      if (cabangId != null) {
        final cabang = await _lokal.ambilCabangById(cabangId);
        final brands = await _lokal.ambilSemuaBrandAktif();
        if (cabang != null && brands.isNotEmpty) {
          final brand = brands.firstWhere(
            (b) => b.id == cabang.brandId,
            orElse: () => brands.first,
          );
          return StatusAwalAplikasi(
            sesiAktif: true,
            peranAktif: 'staff',
            brandStaff: brand,
            cabangStaff: cabang,
          );
        }
      }
    }

    final profil = await _lokal.ambilProfilOwner();
    return StatusAwalAplikasi(
      sesiAktif:
          sesiAktif && peran == 'owner' && profil != null && profil.sudahAdaPin,
      peranAktif: peran,
      profilOwner: profil,
    );
  }

  // =========================================================
  // AUTENTIKASI OWNER (SUPER ADMIN)
  // =========================================================

  Future<HasilAuth> masukDenganGoogle() async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Tidak ada koneksi internet. Login Google membutuhkan internet.',
      );
    }

    try {
      await _pastikanGoogleSiap();

      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}

      final akunGoogle = await GoogleSignIn.instance.authenticate();
      final idToken = akunGoogle.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        return const HasilAuth(
          tipe: TipeHasilAuth.gagal,
          pesan: 'Token Google tidak ditemukan. Periksa konfigurasi Web Client ID.',
        );
      }

      final profilLokal = await _lokal.ambilProfilOwner();
      final emailGoogleBaru = akunGoogle.email.toLowerCase().trim();
      final akunBerbeda = profilLokal != null &&
          profilLokal.email.toLowerCase().trim() != emailGoogleBaru;

      if (akunBerbeda) {
        final jumlahPending = await _lokal.hitungAntreanBelumTerkirim();
        if (jumlahPending > 0) {
          return HasilAuth(
            tipe: TipeHasilAuth.butuhSyncDulu,
            pesan:
                'Masih ada $jumlahPending data offline dari akun ${profilLokal.email} yang belum tersinkron. Sinkronkan terlebih dahulu sebelum berganti akun.',
          );
        }
      }

      final responAuth = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );

      final userSupabase = responAuth.user;
      if (userSupabase == null) {
        return const HasilAuth(
          tipe: TipeHasilAuth.gagal,
          pesan: 'Gagal memverifikasi akun ke server Supabase.',
        );
      }

      if (akunBerbeda) {
        await _lokal.bersihkanDataAkun();
      }

      final dataRemote = await _supabase
          .from('profil_owner')
          .select()
          .eq('id', userSupabase.id)
          .maybeSingle();

      final sekarangIso = DateTime.now().toIso8601String();
      final namaDefault = (akunGoogle.displayName?.trim().isNotEmpty ?? false)
          ? akunGoogle.displayName!.trim()
          : emailGoogleBaru.split('@').first;

      late ProfilOwner profilFinal;

      if (dataRemote == null) {
        final dataBaru = {
          'id': userSupabase.id,
          'email': emailGoogleBaru,
          'nama': namaDefault,
          'foto_url': akunGoogle.photoUrl,
          'pin_hash': null,
          'dibuat_pada': sekarangIso,
          'diperbarui_pada': sekarangIso,
        };
        await _supabase.from('profil_owner').upsert(dataBaru);
        profilFinal = ProfilOwner.dariMap(dataBaru);
      } else {
        profilFinal = ProfilOwner.dariMap(dataRemote);
      }

      await _lokal.simpanProfilOwner(profilFinal);
      await _lokal.resetStatusCooldown(kunciCooldownOwner);
      await _lokal.simpanNilaiSesi('terakhir_sync', sekarangIso);

      if (!profilFinal.sudahAdaPin) {
        await _lokal.aturSesiAktif(false, peran: 'owner');
        return HasilAuth(
          tipe: TipeHasilAuth.perluBuatPin,
          profil: profilFinal,
        );
      }

      await _lokal.aturSesiAktif(true, peran: 'owner');
      // Tarik seluruh data toko Owner di latar belakang
      LayananSync.instansi.sinkronkanSemuaOwner();

      return HasilAuth(
        tipe: TipeHasilAuth.suksesDashboard,
        profil: profilFinal,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const HasilAuth(tipe: TipeHasilAuth.dibatalkan);
      }
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Login Google gagal (${e.code.name}): ${e.description ?? ''}',
      );
    } on PostgrestException catch (e) {
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan:
            'Gagal mengakses database Supabase (${e.code ?? '-'}): ${e.message}. Pastikan skrip SQL tabel sudah dijalankan.',
      );
    } on AuthException catch (e) {
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Autentikasi Supabase gagal: ${e.message}',
      );
    } catch (e) {
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Terjadi kesalahan saat login Google: $e',
      );
    }
  }

  Future<HasilAuth> simpanPinBaru({
    required ProfilOwner profil,
    required String pinBaru,
  }) async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Butuh koneksi internet untuk menyimpan PIN ke server.',
      );
    }

    try {
      final hashPin = UtilKeamanan.hashPin(pinBaru, profil.id);
      final sekarangIso = DateTime.now().toIso8601String();

      await _supabase.from('profil_owner').upsert({
        'id': profil.id,
        'email': profil.email,
        'nama': profil.nama,
        'foto_url': profil.fotoUrl,
        'pin_hash': hashPin,
        'diperbarui_pada': sekarangIso,
      });

      final profilTerbaru = profil.salinDengan(
        pinHash: hashPin,
        diperbaruiPada: sekarangIso,
      );

      await _lokal.simpanProfilOwner(profilTerbaru);
      await _lokal.resetStatusCooldown(kunciCooldownOwner);
      await _lokal.simpanNilaiSesi('terakhir_sync', sekarangIso);
      await _lokal.aturSesiAktif(true, peran: 'owner');

      return HasilAuth(
        tipe: TipeHasilAuth.suksesDashboard,
        profil: profilTerbaru,
      );
    } catch (e) {
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Gagal menyimpan PIN: $e',
      );
    }
  }

  Future<StatusCooldown> ambilCooldownOwner() {
    return _lokal.ambilStatusCooldown(kunciCooldownOwner);
  }

  /// Memverifikasi PIN Owner (berjalan 100% offline maupun online).
  /// Dipakai di Login PIN Owner, Konfirmasi Hapus Brand/Cabang, & Void Transaksi.
  Future<HasilAuth> verifikasiPinOwner(
    String pinInput, {
    bool aktifkanSesi = true,
  }) async {
    final profil = await _lokal.ambilProfilOwner();
    if (profil == null || !profil.sudahAdaPin) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Data akun lokal tidak ditemukan. Silakan masuk dengan Google.',
      );
    }

    final cooldownSaatIni = await _lokal.ambilStatusCooldown(kunciCooldownOwner);
    if (cooldownSaatIni.sedangCooldown) {
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan:
            'Terlalu banyak percobaan salah. Tunggu ${cooldownSaatIni.sisaDetik()} detik.',
        cooldown: cooldownSaatIni,
      );
    }

    final cocok = UtilKeamanan.verifikasiPin(
      pinInput: pinInput,
      idPemilik: profil.id,
      hashTersimpan: profil.pinHash!,
    );

    if (!cocok) {
      final gagalBaru = cooldownSaatIni.jumlahGagal + 1;
      int waktuSelesaiMs = 0;
      String pesanError;

      if (gagalBaru >= ConfigAplikasi.batasGagalPin) {
        final kelipatan = gagalBaru - (ConfigAplikasi.batasGagalPin - 1);
        final durasiDetik = kelipatan * ConfigAplikasi.kelipatanCooldownDetik;
        waktuSelesaiMs = DateTime.now()
            .add(Duration(seconds: durasiDetik))
            .millisecondsSinceEpoch;
        pesanError =
            'PIN salah ($gagalBaru kali). Coba lagi dalam $durasiDetik detik.';
      } else {
        final sisaPercobaan = ConfigAplikasi.batasGagalPin - gagalBaru;
        pesanError = 'PIN salah. Sisa $sisaPercobaan kali percobaan sebelum jeda.';
      }

      final cooldownBaru = StatusCooldown(
        jumlahGagal: gagalBaru,
        waktuSelesaiMs: waktuSelesaiMs,
      );
      await _lokal.simpanStatusCooldown(kunciCooldownOwner, cooldownBaru);

      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: pesanError,
        cooldown: cooldownBaru,
      );
    }

    await _lokal.resetStatusCooldown(kunciCooldownOwner);
    if (aktifkanSesi) {
      await _lokal.aturSesiAktif(true, peran: 'owner');
      LayananSync.instansi.sinkronkanSemuaOwner();
    }

    return HasilAuth(
      tipe: TipeHasilAuth.suksesDashboard,
      profil: profil,
      cooldown: StatusCooldown.kosong,
    );
  }

  Future<HasilAuth> verifikasiLupaPinGoogle() async {
    final profilLokal = await _lokal.ambilProfilOwner();
    if (profilLokal == null) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Tidak ada akun tersimpan di perangkat ini.',
      );
    }

    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Lupa PIN membutuhkan koneksi internet untuk verifikasi Google.',
      );
    }

    try {
      await _pastikanGoogleSiap();
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}

      final akunGoogle = await GoogleSignIn.instance.authenticate();
      final emailDipilih = akunGoogle.email.toLowerCase().trim();
      final emailTersimpan = profilLokal.email.toLowerCase().trim();

      if (emailDipilih != emailTersimpan) {
        return HasilAuth(
          tipe: TipeHasilAuth.gagal,
          pesan:
              'Email tidak cocok. Pilih akun Google "$emailTersimpan" untuk mereset PIN.',
        );
      }

      final idToken = akunGoogle.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        return const HasilAuth(
          tipe: TipeHasilAuth.gagal,
          pesan: 'Token Google tidak valid.',
        );
      }

      await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );

      await _lokal.resetStatusCooldown(kunciCooldownOwner);

      return HasilAuth(
        tipe: TipeHasilAuth.perluBuatPin,
        profil: profilLokal,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return const HasilAuth(tipe: TipeHasilAuth.dibatalkan);
      }
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Verifikasi Google gagal: ${e.description ?? e.code.name}',
      );
    } catch (e) {
      return HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Gagal memverifikasi akun Google: $e',
      );
    }
  }

  Future<HasilAuth> ubahPinOwner({
    required String pinLama,
    required String pinBaru,
  }) async {
    if (pinBaru == pinLama) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'PIN baru tidak boleh sama dengan PIN lama.',
      );
    }

    final cekLama = await verifikasiPinOwner(pinLama, aktifkanSesi: false);
    if (cekLama.tipe != TipeHasilAuth.suksesDashboard || cekLama.profil == null) {
      return cekLama;
    }

    final profil = cekLama.profil!;
    final hashBaru = UtilKeamanan.hashPin(pinBaru, profil.id);
    final sekarangIso = DateTime.now().toIso8601String();
    final profilTerbaru = profil.salinDengan(
      pinHash: hashBaru,
      diperbaruiPada: sekarangIso,
    );

    await _lokal.simpanProfilOwner(profilTerbaru);

    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online && _supabase.auth.currentUser != null) {
      try {
        await _supabase.from('profil_owner').update({
          'pin_hash': hashBaru,
          'diperbarui_pada': sekarangIso,
        }).eq('id', profil.id);
        await _lokal.simpanNilaiSesi('terakhir_sync', sekarangIso);
        return HasilAuth(
          tipe: TipeHasilAuth.suksesDashboard,
          pesan: 'PIN Owner berhasil diperbarui.',
          profil: profilTerbaru,
        );
      } catch (_) {}
    }

    await _lokal.tambahAntreanSync(
      tabelTujuan: 'profil_owner',
      aksi: 'update',
      dataId: profil.id,
      payload: {
        'pin_hash': hashBaru,
        'diperbarui_pada': sekarangIso,
      },
    );

    return HasilAuth(
      tipe: TipeHasilAuth.suksesDashboard,
      pesan: 'PIN disimpan lokal dan akan disinkronkan saat online.',
      profil: profilTerbaru,
    );
  }

  Future<HasilAuth> perbaruiNamaOwner(String namaBaru) async {
    final profil = await _lokal.ambilProfilOwner();
    if (profil == null) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Profil tidak ditemukan.',
      );
    }

    final bersih = namaBaru.trim();
    if (bersih.isEmpty) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Nama tidak boleh kosong.',
      );
    }

    final sekarangIso = DateTime.now().toIso8601String();
    final profilTerbaru = profil.salinDengan(
      nama: bersih,
      diperbaruiPada: sekarangIso,
    );
    await _lokal.simpanProfilOwner(profilTerbaru);

    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online && _supabase.auth.currentUser != null) {
      try {
        await _supabase.from('profil_owner').update({
          'nama': bersih,
          'diperbarui_pada': sekarangIso,
        }).eq('id', profil.id);
        await _lokal.simpanNilaiSesi('terakhir_sync', sekarangIso);
        return HasilAuth(
          tipe: TipeHasilAuth.suksesDashboard,
          pesan: 'Nama berhasil diperbarui.',
          profil: profilTerbaru,
        );
      } catch (_) {}
    }

    await _lokal.tambahAntreanSync(
      tabelTujuan: 'profil_owner',
      aksi: 'update',
      dataId: profil.id,
      payload: {
        'nama': bersih,
        'diperbarui_pada': sekarangIso,
      },
    );

    return HasilAuth(
      tipe: TipeHasilAuth.suksesDashboard,
      pesan: 'Nama disimpan lokal dan masuk antrean sinkronisasi.',
      profil: profilTerbaru,
    );
  }

  Future<HasilAuth> sinkronkanSekarang() async {
    final res = await LayananSync.instansi.sinkronkanSemuaOwner();
    final profil = await _lokal.ambilProfilOwner();
    return HasilAuth(
      tipe: res.sukses ? TipeHasilAuth.suksesDashboard : TipeHasilAuth.gagal,
      pesan: res.pesan,
      profil: profil,
    );
  }

  Future<HasilAuth> keluarOwner({bool paksaAbaikanOffline = false}) async {
    final pending = await _lokal.hitungAntreanBelumTerkirim();
    if (pending > 0 && !paksaAbaikanOffline) {
      return HasilAuth(
        tipe: TipeHasilAuth.butuhSyncDulu,
        pesan:
            'Masih ada $pending data offline yang belum tersinkron ke server. Disarankan sinkronkan terlebih dahulu.',
      );
    }

    await _lokal.resetStatusCooldown(kunciCooldownOwner);
    await _lokal.aturSesiAktif(false);

    return const HasilAuth(
      tipe: TipeHasilAuth.suksesDashboard,
      pesan: 'Berhasil keluar dari akun.',
    );
  }

  // =========================================================
  // AUTENTIKASI STAFF (KODE CABANG 6 KARAKTER & PIN SHIFT)
  // =========================================================

  /// Login awal HP Kasir menggunakan 6 karakter Kode Cabang (wajib online saat setup awal).
  Future<HasilAuth> masukStaffDenganKode(String kodeInput) async {
    final kode = kodeInput.trim().toUpperCase();
    if (kode.length != ConfigAplikasi.panjangKodeCabang) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Kode Cabang wajib terdiri dari 6 karakter.',
      );
    }

    final perangkatId =
        await _lokal.ambilNilaiSesi('id_perangkat_unik') ?? UtilKeamanan.buatUuid();
    await _lokal.simpanNilaiSesi('id_perangkat_unik', perangkatId);

    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online) {
      try {
        final respon = await _supabase.rpc(
          'masuk_dengan_kode_cabang',
          params: {
            'p_kode': kode,
            'p_perangkat_id': perangkatId,
          },
        );

        if (respon is Map<String, dynamic> && respon['cabang'] != null) {
          final brand = Brand.dariMap({
            ...Map<String, dynamic>.from(respon['brand'] as Map),
            'sudah_tersinkron': true,
          });
          final cabang = Cabang.dariMap({
            ...Map<String, dynamic>.from(respon['cabang'] as Map),
            'sudah_tersinkron': true,
          });

          await _lokal.simpanBrand(brand);
          await _lokal.simpanCabang(cabang);

          await _lokal.simpanNilaiSesi('staff_owner_id', cabang.ownerId);
          await _lokal.simpanNilaiSesi('staff_cabang_id', cabang.id);
          await _lokal.simpanNilaiSesi('staff_kode_aktif', cabang.kodeCabang);
          await _lokal.simpanNilaiSesi('id_cabang_terakhir', cabang.id);
          await _lokal.simpanNilaiSesi('nama_cabang_terakhir', cabang.nama);
          await _lokal.simpanNilaiSesi('owner_cabang_terakhir', cabang.ownerId);
          await _lokal.simpanNilaiSesi('kode_cabang_terakhir', cabang.kodeCabang);

          if (respon['produk'] is List) {
            for (final p in respon['produk'] as List) {
              await _lokal.simpanProduk(
                Produk.dariMap(Map<String, dynamic>.from(p as Map)),
              );
            }
          }
          if (respon['karyawan'] is List) {
            for (final k in respon['karyawan'] as List) {
              await _lokal.simpanKaryawan(
                Karyawan.dariMap(Map<String, dynamic>.from(k as Map)),
              );
            }
          }
          if (respon['diskon'] is List) {
            for (final d in respon['diskon'] as List) {
              await _lokal.simpanDiskon(
                Diskon.dariMap(Map<String, dynamic>.from(d as Map)),
              );
            }
          }
          if (respon['pengaturan_bayar'] is Map) {
            await _lokal.simpanPengaturanBayar(
              PengaturanBayar.dariMap(
                Map<String, dynamic>.from(respon['pengaturan_bayar'] as Map),
              ),
            );
          }
          if (respon['pengaturan_struk'] is Map) {
            await _lokal.simpanPengaturanStruk(
              PengaturanStruk.dariMap(
                Map<String, dynamic>.from(respon['pengaturan_struk'] as Map),
              ),
            );
          }

          await _lokal.simpanNilaiSesi(
            'terakhir_sync',
            DateTime.now().toIso8601String(),
          );
          await _lokal.aturSesiAktif(true, peran: 'staff');

          return HasilAuth(
            tipe: TipeHasilAuth.suksesDashboard,
            brandStaff: brand,
            cabangStaff: cabang,
          );
        }

        // Server merespons namun kode tidak cocok (sudah diubah Owner / cabang nonaktif).
        // Jangan fallback ke cache lokal agar kode lama tidak bisa dipakai login.
        return HasilAuth(
          tipe: TipeHasilAuth.gagal,
          pesan:
              'Kode Cabang "$kode" tidak valid atau sudah diubah oleh Owner.',
        );
      } catch (_) {
        // Jika gagal terhubung ke server, cek fallback lokal (untuk uji 1 HP / gangguan jaringan).
      }
    }

    // Fallback lokal jika offline atau cabang sudah ada di SQLite perangkat yang sama
    final cabangLokal = await _lokal.ambilCabangByKode(kode);
    if (cabangLokal != null) {
      final brands = await _lokal.ambilSemuaBrandAktif();
      final brandLokal = brands.firstWhere(
        (b) => b.id == cabangLokal.brandId,
        orElse: () => Brand(
          id: cabangLokal.brandId,
          ownerId: cabangLokal.ownerId,
          nama: 'POS App',
          kategori: 'Umum',
          dibuatPada: cabangLokal.dibuatPada,
          diperbaruiPada: cabangLokal.diperbaruiPada,
        ),
      );
      await _lokal.simpanNilaiSesi('staff_owner_id', cabangLokal.ownerId);
      await _lokal.simpanNilaiSesi('staff_cabang_id', cabangLokal.id);
      await _lokal.simpanNilaiSesi('staff_kode_aktif', cabangLokal.kodeCabang);
      await _lokal.simpanNilaiSesi('id_cabang_terakhir', cabangLokal.id);
      await _lokal.simpanNilaiSesi('nama_cabang_terakhir', cabangLokal.nama);
      await _lokal.simpanNilaiSesi(
        'owner_cabang_terakhir',
        cabangLokal.ownerId,
      );
      await _lokal.simpanNilaiSesi(
        'kode_cabang_terakhir',
        cabangLokal.kodeCabang,
      );
      await _lokal.aturSesiAktif(true, peran: 'staff');

      return HasilAuth(
        tipe: TipeHasilAuth.suksesDashboard,
        brandStaff: brandLokal,
        cabangStaff: cabangLokal,
      );
    }

    return HasilAuth(
      tipe: TipeHasilAuth.gagal,
      pesan: online
          ? 'Kode Cabang "$kode" tidak ditemukan atau sudah tidak aktif.'
          : 'Butuh koneksi internet untuk setup pertama perangkat kasir.',
    );
  }

  /// Verifikasi PIN pribadi Karyawan aktif (4 digit) secara 100% offline.
  Future<HasilVerifikasiShift> verifikasiPinShift({
    required String cabangId,
    required String pinInput,
  }) async {
    if (pinInput.length != ConfigAplikasi.panjangPinStaff) {
      return const HasilVerifikasiShift(
        berhasil: false,
        pesan: 'Masukkan 4 digit PIN Karyawan.',
      );
    }

    // Cek kecocokan dengan daftar Staff cabang di SQLite
    final daftarKaryawan = await _lokal.ambilKaryawanCabang(cabangId);
    final hashInput = UtilKeamanan.hashPin(pinInput, cabangId);

    for (final k in daftarKaryawan) {
      if (k.pinHash == hashInput) {
        if (k.cuti) {
          return HasilVerifikasiShift(
            berhasil: false,
            pesan:
                '${k.nama} sedang berstatus Nonaktif. PIN dinonaktifkan sementara oleh Owner.',
          );
        }
        return HasilVerifikasiShift(
          berhasil: true,
          karyawan: k,
          pesan: 'Selamat bertugas, ${k.nama}!',
        );
      }
    }

    return const HasilVerifikasiShift(
      berhasil: false,
      pesan: 'PIN tidak dikenali. Periksa kembali PIN Anda atau hubungi Owner.',
    );
  }

  /// Fitur darurat "Minta Kode" dari halaman Login Staff.
  /// Memverifikasi Nama Karyawan + PIN 4 digit terlebih dahulu sebelum mengirim
  /// notifikasi permintaan kode ke Owner.
  Future<HasilAuth> mintaKodeKeOwner({
    required String namaKaryawan,
    required String pinKaryawan,
  }) async {
    final namaBersih = namaKaryawan.trim();
    final pinBersih = pinKaryawan.trim();
    if (namaBersih.isEmpty || pinBersih.length != ConfigAplikasi.panjangPinStaff) {
      return const HasilAuth(
        tipe: TipeHasilAuth.gagal,
        pesan: 'Masukkan Nama Karyawan dan 4 digit PIN yang valid.',
      );
    }

    final jejakCabangId = await _lokal.ambilNilaiSesi('id_cabang_terakhir');
    final online = await UtilKeamanan.cekKoneksiInternet();

    if (online) {
      try {
        await _supabase.rpc(
          'minta_kode_cabang',
          params: {
            'p_cabang_id': jejakCabangId,
            'p_nama_karyawan': namaBersih,
            'p_pin': pinBersih,
          },
        );
        return const HasilAuth(
          tipe: TipeHasilAuth.suksesDashboard,
          pesan:
              'Permintaan Kode Cabang telah dikirim ke notifikasi Owner. Tunggu Owner mengirimkan kode terbaru.',
        );
      } catch (e) {
        final teksErr = e.toString().toLowerCase();
        if (teksErr.contains('tidak cocok') ||
            teksErr.contains('tidak ditemukan') ||
            teksErr.contains('cuti')) {
          return const HasilAuth(
            tipe: TipeHasilAuth.gagal,
            pesan:
                'Nama atau PIN karyawan tidak cocok, atau karyawan sedang tidak aktif.',
          );
        }
      }
    }

    // Fallback lokal (khusus uji 1 HP jika data karyawan sudah tersimpan di SQLite)
    if (jejakCabangId != null && jejakCabangId.isNotEmpty) {
      final daftarK = await _lokal.ambilKaryawanCabang(jejakCabangId);
      final hashInput = UtilKeamanan.hashPin(pinBersih, jejakCabangId);
      for (final k in daftarK) {
        if (k.aktif &&
            k.nama.trim().toLowerCase() == namaBersih.toLowerCase() &&
            k.pinHash == hashInput) {
          final cabang = await _lokal.ambilCabangById(jejakCabangId);
          final namaCabang = cabang?.nama ?? 'Cabang';
          final infoEmail = k.email.isNotEmpty ? ' (${k.email})' : '';
          await _lokal.simpanNotifikasi(
            NotifikasiApp(
              id: UtilKeamanan.buatUuid(),
              ownerId: k.ownerId,
              brandId: k.brandId,
              cabangId: k.cabangId,
              targetPeran: 'owner',
              judul: 'Permintaan Kode Cabang',
              pesan: '${k.nama}$infoEmail meminta Kode Cabang $namaCabang.',
              tipe: 'minta_kode',
              dibuatPada: DateTime.now().toIso8601String(),
            ),
          );
          return const HasilAuth(
            tipe: TipeHasilAuth.suksesDashboard,
            pesan:
                'Permintaan Kode Cabang telah dikirim ke notifikasi Owner.',
          );
        }
      }
    }

    return HasilAuth(
      tipe: TipeHasilAuth.gagal,
      pesan: online
          ? 'Nama atau PIN karyawan tidak cocok, atau belum terdaftar di cabang.'
          : 'Fitur Minta Kode membutuhkan koneksi internet.',
    );
  }

  Future<HasilAuth> keluarStaff({bool paksaAbaikanOffline = false}) async {
    final pending = await _lokal.hitungAntreanBelumTerkirim();
    if (pending > 0 && !paksaAbaikanOffline) {
      return HasilAuth(
        tipe: TipeHasilAuth.butuhSyncDulu,
        pesan:
            'Masih ada $pending data offline belum tersinkron. Sinkronkan terlebih dahulu sebelum logout.',
      );
    }

    // Jika perangkat juga menyimpan akun Owner (mode uji 1 HP), cukup nonaktifkan sesi staff
    final adaOwner = await _lokal.ambilProfilOwner() != null;
    if (adaOwner) {
      await _lokal.aturSesiAktif(false, peran: 'owner');
    } else {
      await _lokal.bersihkanDataAkun(simpanJejakCabang: true);
    }

    return const HasilAuth(
      tipe: TipeHasilAuth.suksesDashboard,
      pesan: 'Berhasil keluar dari cabang.',
    );
  }
}
