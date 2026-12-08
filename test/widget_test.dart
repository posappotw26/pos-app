import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/backend/layanan/util_keamanan.dart';
import 'package:pos_app/backend/layanan/util_qris.dart';
import 'package:pos_app/backend/model/model_diskon.dart';
import 'package:pos_app/backend/model/model_produk.dart';
import 'package:pos_app/backend/model/status_cooldown.dart';

void main() {
  group('Pengujian Keamanan PIN & Cooldown', () {
    test('Hash PIN tidak sama dengan teks polos dan konsisten', () {
      const idOwner = 'owner-123';
      const pin = '1234';

      final hash1 = UtilKeamanan.hashPin(pin, idOwner);
      final hash2 = UtilKeamanan.hashPin(pin, idOwner);

      expect(hash1, isNot(equals(pin)));
      expect(hash1, equals(hash2));
      expect(
        UtilKeamanan.verifikasiPin(
          pinInput: '1234',
          idPemilik: idOwner,
          hashTersimpan: hash1,
        ),
        isTrue,
      );
      expect(
        UtilKeamanan.verifikasiPin(
          pinInput: '4321',
          idPemilik: idOwner,
          hashTersimpan: hash1,
        ),
        isFalse,
      );
    });

    test('StatusCooldown menghitung sisa detik dengan benar', () {
      final sekarang = DateTime(2026, 12, 8, 13, 0, 0);
      final selesai = sekarang.add(const Duration(seconds: 15));

      final status = StatusCooldown(
        jumlahGagal: 3,
        waktuSelesaiMs: selesai.millisecondsSinceEpoch,
      );

      expect(status.sisaDetik(sekarang), equals(15));
      expect(
        status.sisaDetik(sekarang.add(const Duration(seconds: 20))),
        equals(0),
      );
    });

    test('Format Rupiah & Kode Cabang 6 karakter', () {
      expect(UtilKeamanan.formatRupiah(45000), equals('Rp 45.000'));
      expect(UtilKeamanan.formatRupiah(1250000), equals('Rp 1.250.000'));
      expect(UtilKeamanan.buatKodeCabang().length, equals(6));
    });
  });

  group('Pengujian Model Produk & Relasi Cabang', () {
    test('Produk.dariMap menangani tersedia null sebagai true dan merapikan cabangIds', () {
      final p = Produk.dariMap({
        'id': ' prod-1 ',
        'brand_id': ' brand-1 ',
        'owner_id': ' owner-1 ',
        'nama': 'Es Kopi Susu',
        'kategori': 'Kopi',
        'harga_dasar': 18000,
        'tersedia': null,
        'cabang_ids': [' cab-1 ', 'cab-2'],
      });

      expect(p.id, equals('prod-1'));
      expect(p.brandId, equals('brand-1'));
      expect(p.tersedia, isTrue);
      expect(p.cabangIds, equals(['cab-1', 'cab-2']));
    });
  });

  group('Pengujian Validator & Konverter QRIS EMVCo', () {
    test('QRIS Merchant valid terbaca nama merchant dan bisa dikonversi ke Dinamis', () {
      final qrisStatis = UtilQris.buatContohQrisDemo('WARUNG KOPI SURABAYA');
      final hasil = UtilQris.validasiQrisMerchant(qrisStatis);

      expect(hasil.valid, isTrue);
      expect(hasil.namaMerchant, equals('WARUNG KOPI SURABAYA'));

      final qrisDinamis = UtilQris.buatQrisDinamis(
        qrisStatis: qrisStatis,
        nominalRupiah: 25000,
      );
      final hasilDinamis = UtilQris.validasiQrisMerchant(qrisDinamis);
      expect(hasilDinamis.valid, isTrue);
      expect(qrisDinamis.contains('010212'), isTrue);
      expect(qrisDinamis.contains('540525000'), isTrue);
    });

    test('Menolak QR Minta pribadi (MCC 4829), QR non-EMVCo, atau CRC16 rusak', () {
      expect(UtilQris.validasiQrisMerchant('https://contoh.com').valid, isFalse);

      // Simulasi QR P2P Transfer / QR Minta (MCC 4829)
      const isiPribadi =
          '00020101021126250014ID.CO.QRIS.WWW01031235204482953033605802ID5910BUDI_MINTA6008SURABAYA6304';
      final qrPribadi = '$isiPribadi${UtilQris.hitungCrc16(isiPribadi)}';
      expect(UtilQris.validasiQrisMerchant(qrPribadi).valid, isFalse);

      final qrisValid = UtilQris.buatContohQrisDemo('TOKO A');
      final qrisRusak = '${qrisValid.substring(0, qrisValid.length - 4)}0000';
      expect(UtilQris.validasiQrisMerchant(qrisRusak).valid, isFalse);
    });
  });

  group('Pengujian Diskon', () {
    test('Perhitungan diskon persen & nominal dengan minimal belanja', () {
      final diskonPersen = Diskon(
        id: 'd1',
        brandId: 'b1',
        ownerId: 'o1',
        nama: 'Promo 10%',
        tipe: 'persen',
        nilai: 10,
        minimalBelanja: 50000,
        dibuatPada: '2026-12-08T00:00:00Z',
        diperbaruiPada: '2026-12-08T00:00:00Z',
      );

      expect(diskonPersen.hitungPotongan(40000), equals(0));
      expect(diskonPersen.hitungPotongan(60000), equals(6000));

      final diskonNominal = Diskon(
        id: 'd2',
        brandId: 'b1',
        ownerId: 'o1',
        nama: 'Potongan 15rb',
        tipe: 'nominal',
        nilai: 15000,
        dibuatPada: '2026-12-08T00:00:00Z',
        diperbaruiPada: '2026-12-08T00:00:00Z',
      );

      expect(diskonNominal.hitungPotongan(10000), equals(10000));
      expect(diskonNominal.hitungPotongan(50000), equals(15000));
    });
  });
}
