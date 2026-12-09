import 'package:flutter/material.dart';

import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';

/// Widget tampilan struk thermal (58mm / 80mm) dengan struktur permanen vs toggle.
/// Digunakan di Live Preview Pengaturan Struk, Layar Sukses, & Riwayat Cetak Ulang.
class PratinjauStruk extends StatelessWidget {
  const PratinjauStruk({
    super.key,
    required this.pengaturan,
    required this.namaBrand,
    required this.cabang,
    this.transaksi,
    this.kunciEkspor,
  });

  final PengaturanStruk pengaturan;
  final String namaBrand;
  final Cabang cabang;
  final Transaksi? transaksi;
  final GlobalKey? kunciEkspor;

  @override
  Widget build(BuildContext context) {
    final lebar = pengaturan.ukuranKertas == '80mm' ? 320.0 : 256.0;
    final daftarItem = transaksi?.daftarItem ??
        const [
          ItemKeranjang(
            kunciUnik: 'contoh-1',
            produkId: 'p1',
            namaProduk: 'Kopi Susu Gula Aren',
            hargaSatuan: 18000,
            varianTerpilih: ['Dingin', 'Less Sugar'],
            tambahanHarga: 2000,
            jumlah: 2,
          ),
          ItemKeranjang(
            kunciUnik: 'contoh-2',
            produkId: 'p2',
            namaProduk: 'Croissant Butter',
            hargaSatuan: 22000,
            jumlah: 1,
          ),
        ];

    final nomorStruk = transaksi?.nomorStruk ?? 'POS-261208-0001';
    final waktu = UtilKeamanan.formatWaktu(
      transaksi?.dibuatPada ?? DateTime.now().toIso8601String(),
    );
    final namaKasir = transaksi?.namaKasir ?? 'Kasir 1';
    final subtotal = transaksi?.subtotal ?? 62000;
    final potongan = transaksi?.potonganDiskon ?? 5000;
    final namaDiskon = transaksi?.namaDiskon ?? 'Promo Hemat';
    final total = transaksi?.totalBayar ?? 57000;
    final metode = (transaksi?.metodeBayar ?? 'tunai').toUpperCase();
    final uangDiterima = transaksi?.uangDiterima ?? 60000;
    final kembalian = transaksi?.kembalian ?? 3000;

    final kartuStruk = Container(
      width: lebar,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontFamily: 'monospace',
          fontSize: 12,
          height: 1.38,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. HEADER
            if (pengaturan.tampilLogo) ...[
              Center(
                child: Container(
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      namaBrand.isNotEmpty ? namaBrand[0].toUpperCase() : 'P',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            Text(
              namaBrand.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
            if (pengaturan.tampilAlamat) ...[
              Text(
                cabang.nama,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (cabang.alamat.isNotEmpty)
                Text(
                  cabang.alamat,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11),
                ),
            ],
            if (pengaturan.tampilTelepon && cabang.telepon.isNotEmpty)
              Text(
                'Telp/WA: ${cabang.telepon}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11),
              ),

            const _GarisStruk(),

            // 3. INFO TRANSAKSI
            _barisInfo('No. Struk', nomorStruk),
            _barisInfo('Tanggal', waktu),
            if (pengaturan.tampilNamaKasir) _barisInfo('Kasir', namaKasir),
            if (transaksi?.apakahVoid == true)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '*** TRANSAKSI DIBATALKAN (VOID) ***',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),

            const _GarisStruk(),

            // 5. DETAIL ITEM (PERMANEN)
            for (final item in daftarItem) ...[
              Text(
                item.namaProduk,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (item.varianTerpilih.isNotEmpty)
                Text(
                  '  + ${item.ringkasanVarian}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '  ${item.jumlah} x ${UtilKeamanan.formatRupiah(item.hargaPerItem)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    UtilKeamanan.formatRupiah(item.subtotal),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],

            const _GarisStruk(),

            // 7. RINGKASAN BAYAR (PERMANEN)
            _barisInfo('Subtotal', UtilKeamanan.formatRupiah(subtotal)),
            if (potongan > 0)
              _barisInfo(
                namaDiskon.isNotEmpty ? 'Diskon ($namaDiskon)' : 'Diskon',
                '-${UtilKeamanan.formatRupiah(potongan)}',
              ),
            const SizedBox(height: 3),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'TOTAL',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                ),
                Text(
                  UtilKeamanan.formatRupiah(total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _barisInfo('Metode', metode),
            if (metode == 'TUNAI') ...[
              _barisInfo('Tunai', UtilKeamanan.formatRupiah(uangDiterima)),
              _barisInfo('Kembalian', UtilKeamanan.formatRupiah(kembalian)),
            ],

            // 9. FOOTER (TOGGLE)
            if (pengaturan.tampilFooter &&
                pengaturan.pesanFooter.trim().isNotEmpty) ...[
              const _GarisStruk(),
              Text(
                pengaturan.pesanFooter.trim(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5),
              ),
            ],
          ],
        ),
      ),
    );

    if (kunciEkspor == null) return Center(child: kartuStruk);
    return Center(
      child: RepaintBoundary(
        key: kunciEkspor,
        child: kartuStruk,
      ),
    );
  }

  Widget _barisInfo(String kiri, String kanan) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          flex: 2,
          child: Text(
            kiri,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 3,
          child: Text(
            kanan,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _GarisStruk extends StatelessWidget {
  const _GarisStruk();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Text(
        '--------------------------------',
        maxLines: 1,
        overflow: TextOverflow.clip,
        textAlign: TextAlign.center,
        style: TextStyle(letterSpacing: 0.5, color: Color(0xFF64748B)),
      ),
    );
  }
}
