import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Indicative country-level retail gold prices. Refresh no more than once/minute.
class GoldPricePage extends StatefulWidget {
  const GoldPricePage({super.key});

  @override
  State<GoldPricePage> createState() => _GoldPricePageState();
}

class _GoldPricePageState extends State<GoldPricePage> {
  Map<String, dynamic>? _saudi;
  Map<String, dynamic>? _india;
  bool _loading = true;
  String? _error;
  DateTime? _updated;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetch(String country) async {
    final response = await http.get(
      Uri.parse('https://goldprice.earth/api/price/$country'),
      headers: const {'User-Agent': 'PocketTracker/1.0 (https://github.com/maniind1593/Money-view-flutter)'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Gold price service returned HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected gold price response.');
    }
    return decoded;
  }

  Future<void> _refresh() async {
    if (_loading == false && mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait([_fetch('SAU'), _fetch('IND')]);
      if (!mounted) return;
      setState(() {
        _saudi = results[0];
        _india = results[1];
        _updated = DateTime.now();
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _number(dynamic value, String currency) {
    if (value is! num) return 'Unavailable';
    return '$currency ${value.toStringAsFixed(2)}';
  }

  Widget _countryCard(String country, String currency, Map<String, dynamic>? data) {
    final gram24 = data?['per_gram_24k'];
    final retail24 = gram24 is Map ? gram24['market'] : null;
    final spot24 = gram24 is Map ? gram24['spot'] : null;
    final retail22 = data?['per_gram_22k_market'];
    final stale = data?['stale'] == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(country, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              if (stale) const Chip(label: Text('Last known price')),
            ]),
            const SizedBox(height: 12),
            _priceRow('24K retail / gram', _number(retail24, currency)),
            _priceRow('22K retail / gram', _number(retail22, currency)),
            _priceRow('24K spot / gram', _number(spot24, currency)),
            _priceRow('Quote updated', DateTime.tryParse(data?['updated']?.toString() ?? '')?.toLocal().toString() ?? 'Unavailable'),
          ],
        ),
      ),
    );
  }

  Widget _priceRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      Expanded(child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Live Gold Rates'),
      actions: [IconButton(onPressed: _loading ? null : _refresh, icon: const Icon(Icons.refresh), tooltip: 'Refresh prices')],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Indicative retail gold prices per gram', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('SAR for Saudi Arabia · INR for India', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        if (_error != null) Card(child: Padding(padding: const EdgeInsets.all(14), child: Text('Could not refresh gold prices. $_error\nCheck your internet connection and try again.'))),
        if (_saudi != null) _countryCard('Saudi Arabia', 'SAR', _saudi),
        if (_india != null) _countryCard('India', 'INR', _india),
        if (_updated != null) Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Checked: ${_updated!.toLocal()}', style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(height: 8),
        const Text('Prices are indicative market estimates, not a jeweller quote. Jewellery making charges and shop-specific premiums may differ. Data refreshes about once per minute.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        const Text('Source: GoldPrice.Earth · goldprice.earth', style: TextStyle(fontSize: 12, decoration: TextDecoration.underline)),
      ],
    ),
  );
}
