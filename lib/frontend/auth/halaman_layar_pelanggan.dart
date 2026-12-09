import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_mirror.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/latar_pola_aplikasi.dart';
import '../komponen/notifikasi_popup.dart';
import '../komponen/tampilan_qris.dart';

/// Mode Layar Pelanggan / Mirror 2 Device (Supabase Realtime — Wajib Online).
/// Masuk cukup dengan 6 karakter Kode Cabang (tanpa PIN shift).
class HalamanLayarPelanggan extends StatefulWidget {
  const HalamanLayarPelanggan({super.key});

  @override
  State<HalamanLayarPelanggan> createState() => _HalamanLayarPelangganState();
}

class _HalamanLayarPelangganState extends State<HalamanLayarPelanggan> {
  final TextEditingController _ctrlKode = TextEditingController();
  bool _terhubung = false;
  bool _memuat = false;
  String _namaBrand = ConfigAplikasi.namaAplikasi;
  String _namaCabang = '';
  RealtimeChannel? _channel;
  DataMirrorPelanggan _dataLayar =
      const DataMirrorPelanggan(tahap: 'standby');

  @override
  void dispose() {
    _putuskanChannel();
    _ctrlKode.dispose();
    super.dispose();
  }

  Future<void> _putuskanChannel() async {
    if (_channel != null) {
      try {
        await Supabase.instance.client.removeChannel(_channel!);
      } catch (_) {}
      _channel = null;
    }
  }

  Future<void> _hubungkanKode() async {
    final kode = _ctrlKode.text.trim().toUpperCase();
    if (kode.length != ConfigAplikasi.panjangKodeCabang) {
      _pesan('Masukkan 6 karakter Kode Cabang.');
      return;
    }

    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      _pesan('Layar Pelanggan (Mirror 2 Device) wajib terhubung ke internet.');
      return;
    }

    setState(() => _memuat = true);

    String? cabangId;
    String namaBrand = ConfigAplikasi.namaAplikasi;
    String namaCabang = '';

    try {
      final respon = await Supabase.instance.client.rpc(
        'cek_kode_layar_pelanggan',
        params: {'p_kode': kode},
      );
      if (respon is Map<String, dynamic> && respon['cabang_id'] != null) {
        cabangId = respon['cabang_id'].toString();
        namaBrand = (respon['nama_brand'] ?? namaBrand).toString();
        namaCabang = (respon['nama_cabang'] ?? '').toString();
      }
    } catch (_) {
      final cabangLokal = await DatabaseLokal.instansi.ambilCabangByKode(kode);
      if (cabangLokal != null) {
        cabangId = cabangLokal.id;
        namaCabang = cabangLokal.nama;
      }
    }

    if (!mounted) return;
    if (cabangId == null) {
      setState(() => _memuat = false);
      _pesan('Kode Cabang "$kode" tidak ditemukan.');
      return;
    }

    await _putuskanChannel();
    _channel = LayananMirror.instansi.dengarkanLayar(
      cabangId: cabangId,
      saatUpdate: (data) {
        if (!mounted) return;
        setState(() => _dataLayar = data);
      },
    );

    setState(() {
      _memuat = false;
      _terhubung = true;
      _namaBrand = namaBrand;
      _namaCabang = namaCabang;
      _dataLayar = DataMirrorPelanggan(
        tahap: 'standby',
        namaBrand: namaBrand,
        namaCabang: namaCabang,
      );
    });
  }

  void _pesan(String teks) {
    NotifikasiPopup.tampilkan(context, teks);
  }

  @override
  Widget build(BuildContext context) {
    if (!_terhubung) {
      return Scaffold(
        appBar: AppBar(title: const Text('Layar Pelanggan (Mirror)')),
        body: LatarPolaAplikasi(
          anak: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: KartuKontainer(
                  padding: const EdgeInsets.all(22),
                  anak: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Hubungkan Perangkat ke-2',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Masukkan 6 karakter Kode Cabang tanpa perlu PIN shift. Layar ini akan menampilkan rincian pesanan, QRIS, dan status bayar secara real-time.',
                        style: TextStyle(fontSize: 13.5, height: 1.45),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _ctrlKode,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: ConfigAplikasi.panjangKodeCabang,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[A-Za-z0-9]'),
                          ),
                        ],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 6,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'A1B2C3',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _memuat ? null : _hubungkanKode,
                        child: _memuat
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.3,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Aktifkan Layar Pelanggan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '$_namaBrand • $_namaCabang',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final yakin = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Putuskan Layar Pelanggan?'),
                  content: const Text(
                    'Sambungan live mirror ke kasir akan dihentikan.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: TemaAplikasi.merahBahaya,
                      ),
                      child: const Text('Putuskan'),
                    ),
                  ],
                ),
              );
              if (yakin != true) return;
              await _putuskanChannel();
              if (mounted) setState(() => _terhubung = false);
            },
            child: const Text('Putuskan'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _bangunKontenLayar(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bangunKontenLayar() {
    switch (_dataLayar.tahap) {
      case 'detail_pesanan':
        return KartuKontainer(
          padding: const EdgeInsets.all(24),
          anak: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Rincian Pesanan Anda',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const Divider(height: 24),
              for (final item in _dataLayar.daftarItem)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item.jumlah}x ${item.namaProduk}${item.varianTerpilih.isNotEmpty ? " (${item.ringkasanVarian})" : ""}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        UtilKeamanan.formatRupiah(item.subtotal),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_dataLayar.potonganDiskon > 0) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Diskon (${_dataLayar.namaDiskon ?? ""})'),
                    Text(
                      '-${UtilKeamanan.formatRupiah(_dataLayar.potonganDiskon)}',
                      style: const TextStyle(
                        color: TemaAplikasi.hijauSukses,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'TOTAL',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    UtilKeamanan.formatRupiah(_dataLayar.totalBayar),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: TemaAplikasi.biruUtama,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case 'qris':
        return KartuKontainer(
          padding: const EdgeInsets.all(24),
          anak: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Silakan Scan QRIS',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              if ((_dataLayar.namaMerchantQris ?? '').isNotEmpty)
                Text(
                  _dataLayar.namaMerchantQris!,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: TemaAplikasi.biruUtama,
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                UtilKeamanan.formatRupiah(_dataLayar.totalBayar),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Masukkan nominal di atas di aplikasi pembayaran Anda',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 16),
              if ((_dataLayar.qrisStatis ?? '').isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: TemaAplikasi.garisTerang, width: 2),
                  ),
                  child: TampilanQris(
                    data: _dataLayar.qrisStatis!,
                    size: 260,
                  ),
                ),
            ],
          ),
        );

      case 'sukses':
        return KartuKontainer(
          padding: const EdgeInsets.all(32),
          anak: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 76,
                color: TemaAplikasi.hijauSukses,
              ),
              const SizedBox(height: 16),
              const Text(
                'Pembayaran Berhasil, Terima Kasih!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              Text(
                UtilKeamanan.formatRupiah(_dataLayar.totalBayar),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: TemaAplikasi.biruUtama,
                ),
              ),
              if (_dataLayar.kembalian > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Kembalian: ${UtilKeamanan.formatRupiah(_dataLayar.kembalian)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        );

      default:
        // Layar Standby saat kasir memilih produk
        return KartuKontainer(
          padding: const EdgeInsets.all(36),
          anak: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _namaBrand,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: TemaAplikasi.biruUtama,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Selamat Datang!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                _namaCabang,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15),
              ),
            ],
          ),
        );
    }
  }
}
