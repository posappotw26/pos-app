import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../model/model_transaksi.dart';

/// Data tampilan yang dikirim real-time ke Layar Pelanggan (Mirror 2 Device).
class DataMirrorPelanggan {
  const DataMirrorPelanggan({
    required this.tahap, // 'standby' | 'detail_pesanan' | 'qris' | 'sukses'
    this.namaBrand = '',
    this.namaCabang = '',
    this.daftarItem = const [],
    this.subtotal = 0,
    this.namaDiskon,
    this.potonganDiskon = 0,
    this.totalBayar = 0,
    this.qrisDinamis,
    this.namaMerchantQris,
    this.kembalian = 0,
  });

  final String tahap;
  final String namaBrand;
  final String namaCabang;
  final List<ItemKeranjang> daftarItem;
  final int subtotal;
  final String? namaDiskon;
  final int potonganDiskon;
  final int totalBayar;
  final String? qrisDinamis;
  final String? namaMerchantQris;
  final int kembalian;

  factory DataMirrorPelanggan.dariMap(Map<String, dynamic> map) {
    final rawItems = (map['daftar_item'] as List?) ?? [];
    return DataMirrorPelanggan(
      tahap: (map['tahap'] ?? 'standby').toString(),
      namaBrand: (map['nama_brand'] ?? '').toString(),
      namaCabang: (map['nama_cabang'] ?? '').toString(),
      daftarItem: rawItems
          .map((e) => ItemKeranjang.dariMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      subtotal: (map['subtotal'] as num?)?.toInt() ?? 0,
      namaDiskon: map['nama_diskon'] as String?,
      potonganDiskon: (map['potongan_diskon'] as num?)?.toInt() ?? 0,
      totalBayar: (map['total_bayar'] as num?)?.toInt() ?? 0,
      qrisDinamis: map['qris_dinamis'] as String?,
      namaMerchantQris: map['nama_merchant_qris'] as String?,
      kembalian: (map['kembalian'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> keMap() {
    return {
      'tahap': tahap,
      'nama_brand': namaBrand,
      'nama_cabang': namaCabang,
      'daftar_item': daftarItem.map((e) => e.keMap()).toList(),
      'subtotal': subtotal,
      'nama_diskon': namaDiskon,
      'potongan_diskon': potonganDiskon,
      'total_bayar': totalBayar,
      'qris_dinamis': qrisDinamis,
      'nama_merchant_qris': namaMerchantQris,
      'kembalian': kembalian,
    };
  }
}

/// Layanan Mirror 2 Device menggunakan Supabase Realtime Broadcast.
/// Sinkronisasi hanya aktif mulai Detail Pesanan, QRIS, hingga Pembayaran Selesai.
class LayananMirror {
  LayananMirror._();

  static final LayananMirror instansi = LayananMirror._();

  RealtimeChannel? _channelAktif;
  String? _cabangTerhubung;

  SupabaseClient get _supabase => Supabase.instance.client;

  /// Menghubungkan HP Kasir untuk mengirim siaran mirror (jika online).
  Future<void> kirimStatus({
    required String cabangId,
    required DataMirrorPelanggan data,
  }) async {
    try {
      if (_cabangTerhubung != cabangId || _channelAktif == null) {
        await putuskan();
        _cabangTerhubung = cabangId;
        _channelAktif = _supabase.channel('mirror_cabang_$cabangId');
        _channelAktif!.subscribe();
      }
      await _channelAktif!.sendBroadcastMessage(
        event: 'update_layar',
        payload: data.keMap(),
      );
    } catch (_) {
      // Tidak menghambat transaksi kasir jika sedang offline
    }
  }

  /// Menghubungkan Perangkat ke-2 (Layar Pelanggan) untuk menerima siaran real-time.
  RealtimeChannel dengarkanLayar({
    required String cabangId,
    required void Function(DataMirrorPelanggan data) saatUpdate,
  }) {
    final channel = _supabase.channel('mirror_cabang_$cabangId');
    channel
        .onBroadcast(
          event: 'update_layar',
          callback: (payload) {
            saatUpdate(DataMirrorPelanggan.dariMap(payload));
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> putuskan() async {
    if (_channelAktif != null) {
      try {
        await _supabase.removeChannel(_channelAktif!);
      } catch (_) {}
      _channelAktif = null;
      _cabangTerhubung = null;
    }
  }
}
